// A Group plan follows its owner's options, can be edited, and each member can
// mark it. Stand-ins only: fake account and database, with made-up names and
// @example.com addresses.
import 'package:bible_read/models/group_schedule.dart';
import 'package:bible_read/services/group_service.dart';
import 'package:bible_read/services/reference_parser.dart';
import 'package:bible_read/widgets/app_bottom_sheet.dart';
import 'package:bible_read/widgets/join_code_keys.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

const _groupName = 'Evening Readers';
const _seededGroupName = 'Morning Readers';
const _renamedGroup = 'Night Readers';
const _joinerUid = 'joiner-1';
const _joinerName = 'Jordan Sample';
const _joinerEmail = 'jordan.sample@example.com';

String _todayKey() => GroupService.dateId(DateTime.now());

Future<void> _seedReader(
  FakeFirebaseFirestore db,
  String uid, {
  required String name,
  required String email,
}) async {
  await db.collection('users').doc(uid).set({'name': name, 'email': email});
  await db
      .collection('users')
      .doc(uid)
      .collection('settings')
      .doc('general')
      .set({
    'syncPromptAnswered': true,
    'autoMarkPlanRead': false,
  });
}

MockFirebaseAuth _readerAuth({
  required String uid,
  required String name,
  required String email,
}) =>
    MockFirebaseAuth(
      signedIn: true,
      mockUser: MockUser(uid: uid, email: email, displayName: name),
    );

Future<void> _enterText(
  WidgetTester tester,
  Finder finder,
  String text,
) async {
  await waitFor(tester, finder);
  await tester.ensureVisible(finder.first);
  await tester.pump(const Duration(milliseconds: 200));
  await tester.enterText(finder.first, text);
  await tester.pump(const Duration(milliseconds: 200));
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pump(const Duration(milliseconds: 200));
}

Future<void> _waitUntil(
  WidgetTester tester,
  Future<bool> Function() done, {
  String? reason,
}) async {
  for (var i = 0; i < 100; i++) {
    if (await done()) return;
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(await done(), isTrue, reason: reason);
}

Future<void> _openSignedIn(WidgetTester tester) async {
  await tester.pumpWidget(MaterialApp(home: mainPage()));
  await tap(tester, find.bySemanticsLabel('Dismiss check-in'));
}

Future<void> _openPath(WidgetTester tester) async {
  await waitFor(tester, find.text('Path'));
  await tap(tester, find.text('Path'));
  await waitFor(tester, find.text('New plan'));
}

Future<void> _startNewGroupPlan(WidgetTester tester, String name) async {
  await _openPath(tester);
  await tap(tester, find.text('New plan'));
  await waitFor(tester, find.byKey(const Key('create_plan_title')));
  await tap(tester, find.text('With a group'));
  await _enterText(tester, find.byKey(const Key('create_plan_title')), name);
}

/// Opens the Group's plan from its card on Path.
Future<void> _openGroupPlan(WidgetTester tester, String name) async {
  final plans = find.byKey(const Key('path-plans'));
  await waitFor(
    tester,
    find.descendant(of: plans, matching: find.text(name)),
  );
  await tap(
    tester,
    find.descendant(of: plans, matching: find.text('Continue')),
  );
  await waitFor(tester, find.text('Full schedule'));
}

Future<List<({String dateKey, DateTime date, List<String> chapters})>>
    _readSchedule(FakeFirebaseFirestore db, String groupId) async {
  final snap =
      await db.collection('groups').doc(groupId).collection('schedule').get();
  final rows = [
    for (final doc in snap.docs)
      (
        dateKey: doc.id,
        date: DateTime.parse(doc.id),
        chapters: List<String>.from(
          (doc.data()['chapters'] as List?) ?? const [],
        ),
      ),
  ];
  rows.sort((a, b) => a.dateKey.compareTo(b.dateKey));
  return rows;
}

Future<String> _seedTwoMemberGroup(
  FakeFirebaseFirestore db, {
  required List<String> chapters,
}) async {
  await _seedReader(db, sampleUid, name: sampleName, email: sampleEmail);
  await _seedReader(db, _joinerUid, name: _joinerName, email: _joinerEmail);
  final service = GroupService(firestore: db);
  final groupId = await service.createGroup(
    ownerUid: sampleUid,
    name: _seededGroupName,
  );
  final code = await service.joinCodeService.ensureGroupCode(groupId);
  await service.joinGroupDirectly(
    groupId: groupId,
    uid: _joinerUid,
    name: _joinerName,
    joinCode: code,
  );
  final now = DateTime.now();
  await service.updateScheduleBatch(
    groupId: groupId,
    schedules: [
      GroupSchedule(
        date: DateTime(now.year, now.month, now.day),
        chapters: chapters,
      ),
    ],
  );
  return groupId;
}

void groupPlanTests() {
  testWidgets('a Group plan follows the options chosen when creating it',
      (tester) async {
    start(signedIn: true);
    await _seedReader(firestore, sampleUid,
        name: sampleName, email: sampleEmail);
    await _openSignedIn(tester);

    await _startNewGroupPlan(tester, _groupName);
    // New Testament, three reading days, and a 90-day pace.
    await tap(tester, find.text('New Testament'));
    await tap(tester, find.byKey(const Key('create_plan_length_dec')));
    await tap(tester, find.byKey(const Key('create_plan_length_dec')));
    for (final day in [2, 4, 6]) {
      await tap(tester, find.byKey(Key('create_plan_day_$day')));
    }
    await tap(tester, find.byKey(const Key('create_plan_submit')));

    // The share-code page shows a 6-character code that resolves to the Group.
    await waitFor(tester, find.byKey(JoinCodeKeys.codeText));
    final code =
        tester.widget<Text>(find.byKey(JoinCodeKeys.codeText)).data ?? '';
    expect(code, hasLength(6));

    final group = (await firestore.collection('groups').get()).docs.single;
    final groupId = group.id;
    final lookup = await firestore.collection('joinCodes').doc(code).get();
    expect(lookup.exists, isTrue);
    expect(lookup.data()?['groupId'], groupId);

    // The saved schedule starts at Matthew 1 and only lands on the chosen
    // weekdays (Mon, Wed, Fri).
    final schedule = await _readSchedule(firestore, groupId);
    expect(schedule, isNotEmpty);
    expect(schedule.first.chapters.first, 'Matthew 1');
    for (final row in schedule) {
      expect(
        const {1, 3, 5},
        contains(row.date.weekday),
        reason:
            'Reading on unchosen weekday ${row.date.weekday} (${row.dateKey})',
      );
    }

    // The saved planConfig matches what was chosen.
    final data = group.data();
    final config = Map<String, dynamic>.from(data['planConfig'] as Map);
    expect(
      List<String>.from(config['books'] as List),
      // The 39 books before Matthew.
      ReferenceParser.allBooks.skip(39).toList(),
    );
    expect(config['startRef'], 'Matthew 1');
    expect(config['mode'], 'chaptersPerDay');
    expect(config['weekdays'], [1, 3, 5]);
    expect(config['chaptersPerDay'], 7);

    // Done leads to the Group's page with just the owner.
    await tap(tester, find.text('Done'));
    await waitFor(tester, find.text('Members · 1'));
    expect(find.text('You'), findsOneWidget);
    expect(find.text('OWNER'), findsOneWidget);
    final members = await group.reference.collection('members').get();
    expect(members.docs, hasLength(1));
    expect(members.docs.single.id, sampleUid);
    expect(members.docs.single.data()['role'], 'owner');

    // Back on Path the Group's plan shows its name and the unread count.
    await tap(tester, find.byTooltip('Back'));
    final plans = find.byKey(const Key('path-plans'));
    await waitFor(
      tester,
      find.descendant(of: plans, matching: find.text(_groupName)),
    );
    expect(
      find.descendant(
        of: plans,
        matching: find.text('0 of ${schedule.length} read'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('creating a Group from Circle without a name saves nothing',
      (tester) async {
    start(signedIn: true);
    await _seedReader(firestore, sampleUid,
        name: sampleName, email: sampleEmail);
    await _openSignedIn(tester);

    await tap(tester, find.text('Circle'));
    await waitFor(tester, find.text('Create a group'));
    await tap(tester, find.text('Create a group'));
    await waitFor(tester, find.byKey(const Key('create_plan_title')));
    expect(find.text('Start group plan'), findsOneWidget);

    await tap(tester, find.byKey(const Key('create_plan_submit')));
    await waitFor(tester, find.text('Please name your group.'));
    expect(
      (await firestore.collection('groups').get()).docs,
      isEmpty,
      reason: 'no Group should be saved without a name',
    );
    expect(find.byKey(const Key('create_plan_title')), findsOneWidget);
  });

  testWidgets('Group settings saves the new name and Public Group',
      (tester) async {
    start(signedIn: true);
    await _seedReader(firestore, sampleUid,
        name: sampleName, email: sampleEmail);
    final service = GroupService(firestore: firestore);
    final groupId = await service.createGroup(
      ownerUid: sampleUid,
      name: _seededGroupName,
    );
    final now = DateTime.now();
    await service.updateScheduleBatch(
      groupId: groupId,
      schedules: [
        GroupSchedule(
          date: DateTime(now.year, now.month, now.day),
          chapters: const ['Genesis 1'],
        ),
      ],
    );
    await _openSignedIn(tester);

    // Circle -> the Group's page -> Group settings.
    await tap(tester, find.text('Circle'));
    await waitFor(
      tester,
      find.widgetWithText(FilterChip, _seededGroupName),
    );
    await tap(tester, find.text('Invite'));
    await waitFor(tester, find.byType(AppSheetSurface));
    await tap(
      tester,
      find.descendant(
        of: find.byType(AppSheetSurface),
        matching: find.text(_seededGroupName),
      ),
    );
    await waitFor(tester, find.byKey(const Key('group_members_invite_row')));
    await tap(tester, find.text('Group settings'));
    await waitFor(tester, find.byKey(const Key('group-settings-name')));

    await _enterText(
      tester,
      find.byKey(const Key('group-settings-name')),
      _renamedGroup,
    );
    expect(find.text('Public Group'), findsOneWidget);
    expect(find.byType(Switch), findsOneWidget);
    await tap(tester, find.byType(Switch));
    await tap(tester, find.byKey(const Key('group-settings-save')));
    await waitFor(tester, find.text('Group settings saved'));

    final saved = await firestore.collection('groups').doc(groupId).get();
    expect(saved.data()?['name'], _renamedGroup);
    expect(saved.data()?['isPublic'], isTrue);

    // Both Path and the Group's plan page show the new name.
    await tap(tester, find.byTooltip('Back'));
    await _openPath(tester);
    final plans = find.byKey(const Key('path-plans'));
    await waitFor(
      tester,
      find.descendant(of: plans, matching: find.text(_renamedGroup)),
    );
    expect(
      find.descendant(of: plans, matching: find.text(_seededGroupName)),
      findsNothing,
    );

    await _openGroupPlan(tester, _renamedGroup);
    expect(find.text(_renamedGroup), findsWidgets);
  });

  testWidgets(
      'marking from the plan page, undoing, and keeping it after reopen',
      (tester) async {
    start(signedIn: true);
    await _seedReader(firestore, sampleUid,
        name: sampleName, email: sampleEmail);
    await _openSignedIn(tester);

    // A Group plan with all seven reading days has a Reading today.
    await _startNewGroupPlan(tester, _groupName);
    await tap(tester, find.byKey(const Key('create_plan_day_7')));
    await tap(tester, find.byKey(const Key('create_plan_submit')));
    await waitFor(tester, find.byKey(JoinCodeKeys.codeText));
    await tap(tester, find.text('Done'));
    await waitFor(tester, find.text('Members · 1'));

    final group = (await firestore.collection('groups').get()).docs.single;
    final groupId = group.id;
    final schedule = await _readSchedule(firestore, groupId);
    final total = schedule.length;
    final todayKey = _todayKey();
    final today = schedule.firstWhere(
      (row) => row.dateKey == todayKey,
      orElse: () =>
          throw StateError('schedule has no Reading today ($todayKey)'),
    );
    final entryRef = group.reference
        .collection('progress')
        .doc(todayKey)
        .collection('entries')
        .doc(sampleUid);

    await tap(tester, find.byTooltip('Back'));
    await _openGroupPlan(tester, _groupName);
    expect(find.text('0 of $total read'), findsOneWidget);

    final row = find.byKey(const ValueKey('schedule-row-0'));

    // Mark with the "I read this with the group" action.
    await tap(tester, find.text('I read this with the group'));
    await waitFor(tester, find.text('1 of $total read'));
    await _waitUntil(tester, () async => (await entryRef.get()).exists,
        reason: "the member's entry for today was not saved");
    final entry = await entryRef.get();
    expect(entry.data()?['count'], today.chapters.length);
    expect(entry.data()?['done'], isTrue);
    expect(entry.data()?['uid'], sampleUid);
    expect(entry.data()?['dateId'], todayKey);
    expect(
      find.descendant(of: row, matching: find.byIcon(Icons.check)),
      findsOneWidget,
    );

    // Undo takes it back on the screen and in the saved data.
    await tap(tester, find.text('Undo'));
    await waitFor(tester, find.text('0 of $total read'));
    expect(
      find.descendant(of: row, matching: find.byIcon(Icons.check)),
      findsNothing,
    );
    await _waitUntil(tester, () async => !(await entryRef.get()).exists,
        reason: "the member's entry was not removed by Undo");

    // Mark with the schedule row.
    await tap(tester, row);
    await waitFor(tester, find.text('1 of $total read'));
    await _waitUntil(tester, () async => (await entryRef.get()).exists,
        reason: "marking the row did not save the member's entry");
    expect((await entryRef.get()).data()?['count'], today.chapters.length);
    expect(
      find.descendant(of: row, matching: find.byIcon(Icons.check)),
      findsOneWidget,
    );

    await tap(tester, find.text('Undo'));
    await waitFor(tester, find.text('0 of $total read'));
    await _waitUntil(tester, () async => !(await entryRef.get()).exists);

    // Mark again and keep it, then reopen the app.
    await tap(tester, row);
    await waitFor(tester, find.text('1 of $total read'));
    await _waitUntil(tester, () async => (await entryRef.get()).exists);

    await reopenApp(tester);
    await tap(tester, find.bySemanticsLabel('Dismiss check-in'));
    await waitFor(tester, find.text('Path'));
    await tap(tester, find.text('Path'));
    final plans = find.byKey(const Key('path-plans'));
    await waitFor(
      tester,
      find.descendant(of: plans, matching: find.text(_groupName)),
    );
    expect(
      find.descendant(
        of: plans,
        matching: find.text('1 of $total read'),
      ),
      findsOneWidget,
    );
    await _openGroupPlan(tester, _groupName);
    expect(find.text('1 of $total read'), findsOneWidget);
    expect(
      find.descendant(of: row, matching: find.byIcon(Icons.check)),
      findsOneWidget,
    );
    expect((await entryRef.get()).exists, isTrue);
  });

  testWidgets('a member is not offered Adjust pace, the owner is',
      (tester) async {
    start(signedIn: true);
    await _seedTwoMemberGroup(firestore, chapters: const ['Genesis 1']);

    // The member: no Adjust pace on Path or on the Group's plan page.
    auth = _readerAuth(
      uid: _joinerUid,
      name: _joinerName,
      email: _joinerEmail,
    );
    await _openSignedIn(tester);
    await _openPath(tester);
    final plans = find.byKey(const Key('path-plans'));
    await waitFor(
      tester,
      find.descendant(of: plans, matching: find.text(_seededGroupName)),
    );
    await tap(tester, find.byTooltip('More actions'));
    await waitFor(tester, find.text('Members and invites'));
    expect(find.text('Adjust pace'), findsNothing);
    Navigator.of(tester.element(find.text('Members and invites'))).pop();
    await tester.pump(const Duration(milliseconds: 300));

    await _openGroupPlan(tester, _seededGroupName);
    expect(find.byTooltip('Adjust pace'), findsNothing);
    expect(find.text('I read this with the group'), findsOneWidget);

    // The owner: Adjust pace is offered.
    auth = _readerAuth(
      uid: sampleUid,
      name: sampleName,
      email: sampleEmail,
    );
    await reopenApp(tester);
    await tap(tester, find.bySemanticsLabel('Dismiss check-in'));
    await _openPath(tester);
    await _openGroupPlan(tester, _seededGroupName);
    expect(find.byTooltip('Adjust pace'), findsOneWidget);
  });

  testWidgets("one member's mark does not mark anyone else", (tester) async {
    start(signedIn: true);
    final groupId = await _seedTwoMemberGroup(
      firestore,
      chapters: const ['Genesis 1', 'Genesis 2'],
    );
    final db = firestore;
    final todayKey = _todayKey();
    final joinerEntryRef = db
        .collection('groups')
        .doc(groupId)
        .collection('progress')
        .doc(todayKey)
        .collection('entries')
        .doc(_joinerUid);
    final ownerEntryRef = db
        .collection('groups')
        .doc(groupId)
        .collection('progress')
        .doc(todayKey)
        .collection('entries')
        .doc(sampleUid);

    // The member marks today from the plan page.
    auth = _readerAuth(
      uid: _joinerUid,
      name: _joinerName,
      email: _joinerEmail,
    );
    await _openSignedIn(tester);
    await _openPath(tester);
    await _openGroupPlan(tester, _seededGroupName);
    await tap(tester, find.text('I read this with the group'));
    await waitFor(tester, find.text('1 of 1 read'));
    await _waitUntil(tester, () async => (await joinerEntryRef.get()).exists);
    final joinerEntry = await joinerEntryRef.get();
    expect(joinerEntry.data()?['count'], 2);
    expect(joinerEntry.data()?['uid'], _joinerUid);
    expect((await ownerEntryRef.get()).exists, isFalse,
        reason: "another member's mark was saved for the owner");

    // The owner still sees it unread.
    auth = _readerAuth(
      uid: sampleUid,
      name: sampleName,
      email: sampleEmail,
    );
    await reopenApp(tester);
    await tap(tester, find.bySemanticsLabel('Dismiss check-in'));
    await _openPath(tester);
    final plans = find.byKey(const Key('path-plans'));
    await waitFor(
      tester,
      find.descendant(of: plans, matching: find.text(_seededGroupName)),
    );
    expect(
      find.descendant(of: plans, matching: find.text('0 of 1 read')),
      findsOneWidget,
    );
    await _openGroupPlan(tester, _seededGroupName);
    expect(find.text('0 of 1 read'), findsOneWidget);
    expect(find.text('I read this with the group'), findsOneWidget);
    expect((await ownerEntryRef.get()).exists, isFalse);
  });
}
