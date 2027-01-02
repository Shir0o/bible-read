// Inviting someone to a Group and seeing each other's progress: two readers
// sharing one stand-in database, reopened as one or the other. Stand-ins only:
// fake account and database, made-up names and @example.com addresses.
import 'package:bible_read/main.dart'
    show IncomingLinkHandler, incomingLinkHandler;
import 'package:bible_read/models/group_schedule.dart';
import 'package:bible_read/pages/check_in_page.dart';
import 'package:bible_read/pages/join_by_code_page.dart';
import 'package:bible_read/pages/main_page.dart';
import 'package:bible_read/services/google_sign_in_factory.dart';
import 'package:bible_read/services/group_service.dart';
import 'package:bible_read/services/join_code_service.dart';
import 'package:bible_read/services/vibration_service.dart';
import 'package:bible_read/widgets/app_bottom_sheet.dart';
import 'package:bible_read/widgets/join_code_keys.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

const _ownerUid = 'owner-1';
const _joinerUid = 'joiner-1';
const _ownerName = 'Alex Sample';
const _joinerName = 'Jordan Sample';
const _ownerEmail = 'alex.sample@example.com';
const _joinerEmail = 'jordan.sample@example.com';
const _groupName = 'Evening Readers';
const _todayChapter = 'Genesis 1';

class _FakeMessaging extends Fake implements FirebaseMessaging {
  @override
  Future<String?> getToken({
    String? vapidKey,
    String? serviceWorkerScriptPath,
  }) async =>
      null;
}

class _QuietVibration extends VibrationService {
  const _QuietVibration();

  @override
  Future<void> warmUp() async {}

  @override
  Future<void> lightImpact() async {}

  @override
  Future<void> mediumImpact() async {}

  @override
  Future<void> heavyImpact() async {}
}

MockFirebaseAuth _readerAuth({
  required String uid,
  required String name,
  required String email,
  bool signedIn = true,
}) =>
    MockFirebaseAuth(
      signedIn: signedIn,
      mockUser: MockUser(uid: uid, email: email, displayName: name),
    );

Future<void> _seedReader(
  FakeFirebaseFirestore db,
  String uid,
  String name,
  String email,
) async {
  await db.collection('users').doc(uid).set({'name': name, 'email': email});
  await db
      .collection('users')
      .doc(uid)
      .collection('settings')
      .doc('general')
      .set({'syncPromptAnswered': true, 'autoMarkPlanRead': false});
}

Future<
    ({
      FakeFirebaseFirestore db,
      String groupId,
      String code,
      String todayKey
    })> _seedGroup() async {
  final db = FakeFirebaseFirestore();
  await _seedReader(db, _ownerUid, _ownerName, _ownerEmail);
  await _seedReader(db, _joinerUid, _joinerName, _joinerEmail);

  final groupService = GroupService(firestore: db);
  final groupId = await groupService.createGroup(
    ownerUid: _ownerUid,
    name: _groupName,
  );
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  await groupService.updateScheduleBatch(
    groupId: groupId,
    schedules: [
      GroupSchedule(date: today, chapters: const [_todayChapter]),
    ],
  );
  final code = await groupService.joinCodeService.ensureGroupCode(groupId);
  return (
    db: db,
    groupId: groupId,
    code: code,
    todayKey: GroupService.dateId(today),
  );
}

Future<IncomingLinkHandler> _pumpApp(
  WidgetTester tester,
  FakeFirebaseFirestore db,
  MockFirebaseAuth auth,
) async {
  final navigatorKey = GlobalKey<NavigatorState>();
  late final IncomingLinkHandler handler;
  handler = IncomingLinkHandler(
    auth: auth,
    navigatorKey: navigatorKey,
    pageBuilder: (code) => JoinByCodePage(
      initialCode: code,
      groupService: GroupService(firestore: db),
      auth: auth,
      vibrationService: const _QuietVibration(),
    ),
  );
  incomingLinkHandler = handler;
  await tester.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      navigatorKey: navigatorKey,
      home: MainPage(
        key: UniqueKey(),
        auth: auth,
        firestore: db,
        messaging: _FakeMessaging(),
        vibrationService: const _QuietVibration(),
        googleSignInProvider: createGoogleSignIn,
      ),
    ),
  );
  await tester.pump();
  return handler;
}

/// Opens the app signed in, closing the day's Check-in when it appears.
Future<IncomingLinkHandler> _openSignedIn(
  WidgetTester tester,
  FakeFirebaseFirestore db,
  MockFirebaseAuth auth,
) async {
  final handler = await _pumpApp(tester, db, auth);
  await tap(tester, find.bySemanticsLabel('Dismiss check-in'));
  await waitFor(tester, find.text('Circle'));
  return handler;
}

Future<void> _waitForGone(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 200 && finder.evaluate().isNotEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(finder, findsNothing);
  await tester.pump(const Duration(milliseconds: 300));
}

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
}

Future<void> _openMembers(
  WidgetTester tester,
  String groupName,
) async {
  await tap(tester, find.text('Circle'));
  await waitFor(tester, find.widgetWithText(FilterChip, groupName));
  await tap(tester, find.text('Invite'));
  await waitFor(tester, find.byType(AppSheetSurface));
  final row = find.descendant(
    of: find.byType(AppSheetSurface),
    matching: find.text(groupName),
  );
  await tap(tester, row);
  await waitFor(tester, find.byKey(const Key('group_members_invite_row')));
}

Future<String> _openInvitePeopleCode(
  WidgetTester tester,
  String groupName,
) async {
  await _openMembers(tester, groupName);
  await tap(tester, find.byKey(const Key('group_members_invite_row')));
  await waitFor(tester, find.byKey(JoinCodeKeys.codeText));
  return tester.widget<Text>(find.byKey(JoinCodeKeys.codeText)).data ?? '';
}

Future<void> _openHaveCodeFromSheet(WidgetTester tester) async {
  await tap(tester, find.text('Invite'));
  await waitFor(tester, find.byType(AppSheetSurface));
  final haveCode = find.descendant(
    of: find.byType(AppSheetSurface),
    matching: find.text('Have a code?'),
  );
  await tap(tester, haveCode);
  await waitFor(tester, find.byKey(JoinCodeKeys.codeField));
}

Future<void> _findCode(WidgetTester tester, String code) async {
  await _enterText(tester, find.byKey(JoinCodeKeys.codeField), code);
  await tap(tester, find.byKey(JoinCodeKeys.findButton));
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _openSharedPlan(WidgetTester tester, String groupName) async {
  await tap(tester, find.text('Path'));
  final plans = find.byKey(const Key('path-plans'));
  await waitFor(
      tester, find.descendant(of: plans, matching: find.text(groupName)));
  final open = find.descendant(of: plans, matching: find.text('Continue'));
  await tap(tester, open);
  await waitFor(tester, find.text('Full schedule'));
}

void invitesTests() {
  late IncomingLinkHandler originalHandler;

  setUp(() {
    originalHandler = incomingLinkHandler;
  });

  tearDown(() {
    incomingLinkHandler = originalHandler;
  });

  testWidgets('owner invites with a code, joiner joins and both see the group',
      (tester) async {
    final seeded = await _seedGroup();
    final ownerAuth = _readerAuth(
      uid: _ownerUid,
      name: _ownerName,
      email: _ownerEmail,
    );
    final joinerAuth = _readerAuth(
      uid: _joinerUid,
      name: _joinerName,
      email: _joinerEmail,
    );

    await _openSignedIn(tester, seeded.db, ownerAuth);
    final code = await _openInvitePeopleCode(tester, _groupName);
    expect(code, seeded.code);
    expect(find.byKey(JoinCodeKeys.codeText), findsOneWidget);

    await _openSignedIn(tester, seeded.db, joinerAuth);
    await tap(tester, find.text('Circle'));
    await waitFor(tester, find.text('Have a code?'));
    await tap(tester, find.text('Have a code?'));
    await waitFor(tester, find.byKey(JoinCodeKeys.codeField));

    // A wrong code finds nobody and joins nothing.
    await _findCode(tester, 'ZZZZZZ');
    await waitFor(tester, find.byKey(JoinCodeKeys.errorText));
    expect(
      find.text(
          "We couldn't find a group with that code. Check it and try again."),
      findsOneWidget,
    );
    expect(find.byKey(JoinCodeKeys.previewCard), findsNothing);
    final unchanged =
        await seeded.db.collection('groups').doc(seeded.groupId).get();
    expect(unchanged.data()?['memberCount'], 1);
    final before = await seeded.db
        .collection('groups')
        .doc(seeded.groupId)
        .collection('members')
        .doc(_joinerUid)
        .get();
    expect(before.exists, isFalse);

    // The shared code previews the group before joining.
    await _findCode(tester, code);
    await waitFor(tester, find.byKey(JoinCodeKeys.previewCard));
    final preview = find.byKey(JoinCodeKeys.previewCard);
    expect(
      find.descendant(of: preview, matching: find.text(_groupName)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: preview, matching: find.text('1 member')),
      findsOneWidget,
    );
    await tap(tester, find.byKey(JoinCodeKeys.confirmButton));
    await _waitForGone(tester, find.byType(JoinByCodePage));

    final joinedGroup =
        await seeded.db.collection('groups').doc(seeded.groupId).get();
    expect(joinedGroup.data()?['memberCount'], 2);
    final joinedMember = await seeded.db
        .collection('groups')
        .doc(seeded.groupId)
        .collection('members')
        .doc(_joinerUid)
        .get();
    expect(joinedMember.exists, isTrue);
    expect(joinedMember.data()?['name'], _joinerName);
    expect(joinedMember.data()?['joinCode'], code);

    // The same code again says the reader is already in the group.
    await _openSignedIn(tester, seeded.db, joinerAuth);
    await tap(tester, find.text('Circle'));
    await waitFor(tester, find.widgetWithText(FilterChip, _groupName));
    await _openHaveCodeFromSheet(tester);
    await _findCode(tester, code);
    await waitFor(tester, find.byKey(JoinCodeKeys.previewCard));
    expect(find.text("You're already in this group"), findsOneWidget);
    expect(find.byKey(JoinCodeKeys.confirmButton), findsNothing);
    final members = await seeded.db
        .collection('groups')
        .doc(seeded.groupId)
        .collection('members')
        .get();
    expect(members.docs, hasLength(2));

    // Each reader's Members list shows both of them.
    await _openSignedIn(tester, seeded.db, joinerAuth);
    await _openMembers(tester, _groupName);
    await waitFor(tester, find.text('Members · 2'));
    expect(find.text('You'), findsOneWidget);
    expect(find.text(_ownerName), findsOneWidget);

    await _openSignedIn(tester, seeded.db, ownerAuth);
    await _openMembers(tester, _groupName);
    await waitFor(tester, find.text('Members · 2'));
    expect(find.text('You'), findsOneWidget);
    expect(find.text(_joinerName), findsOneWidget);

    // The joiner's Path lists the Group's plan with its schedule.
    await _openSignedIn(tester, seeded.db, joinerAuth);
    await tap(tester, find.text('Path'));
    final plans = find.byKey(const Key('path-plans'));
    await waitFor(
      tester,
      find.descendant(of: plans, matching: find.text(_groupName)),
    );
    expect(
      find.descendant(
        of: plans,
        matching: find.text('Reading together · 2 members'),
      ),
      findsOneWidget,
    );
    await _openSharedPlan(tester, _groupName);
    expect(find.text(_todayChapter), findsWidgets);
  });

  testWidgets('the owner sees the joiner read today in the group',
      (tester) async {
    final seeded = await _seedGroup();
    await GroupService(firestore: seeded.db).joinGroupDirectly(
      groupId: seeded.groupId,
      uid: _joinerUid,
      name: _joinerName,
      joinCode: seeded.code,
    );
    final ownerAuth = _readerAuth(
      uid: _ownerUid,
      name: _ownerName,
      email: _ownerEmail,
    );
    final joinerAuth = _readerAuth(
      uid: _joinerUid,
      name: _joinerName,
      email: _joinerEmail,
    );

    // Before anyone reads, each sees the other as not yet today.
    await _openSignedIn(tester, seeded.db, ownerAuth);
    await _openMembers(tester, _groupName);
    await waitFor(tester, find.text('Members · 2'));
    expect(find.text('0 read today'), findsOneWidget);
    expect(find.text('Not yet today'), findsNWidgets(2));
    expect(find.text(_joinerName), findsOneWidget);

    await _openSignedIn(tester, seeded.db, joinerAuth);
    await _openMembers(tester, _groupName);
    await waitFor(tester, find.text('Members · 2'));
    expect(find.text('0 read today'), findsOneWidget);
    expect(find.text('Not yet today'), findsNWidgets(2));
    expect(find.text(_ownerName), findsOneWidget);

    // The joiner marks today's Reading in the Group's plan.
    await _openSignedIn(tester, seeded.db, joinerAuth);
    await _openSharedPlan(tester, _groupName);
    await tap(tester, find.text('I read this with the group'));
    await waitFor(tester, find.text("You're in step with your group."));

    final todayKey = seeded.todayKey;
    final joinerEntry = await seeded.db
        .collection('groups')
        .doc(seeded.groupId)
        .collection('progress')
        .doc(todayKey)
        .collection('entries')
        .doc(_joinerUid)
        .get();
    expect(joinerEntry.exists, isTrue);
    expect(joinerEntry.data()?['count'], 1);

    // The owner sees the joiner as read today, the count, and the plan naming
    // the joiner.
    await _openSignedIn(tester, seeded.db, ownerAuth);
    await _openMembers(tester, _groupName);
    await waitFor(tester, find.text('1 read today'));
    expect(find.text('Read today'), findsOneWidget);
    expect(find.text('Not yet today'), findsOneWidget);
    expect(find.text(_joinerName), findsOneWidget);

    await _openSignedIn(tester, seeded.db, ownerAuth);
    await _openSharedPlan(tester, _groupName);
    await waitFor(tester, find.text('Jordan have read'));
  });

  testWidgets('the joiner sees the owner read today in the group',
      (tester) async {
    final seeded = await _seedGroup();
    await GroupService(firestore: seeded.db).joinGroupDirectly(
      groupId: seeded.groupId,
      uid: _joinerUid,
      name: _joinerName,
      joinCode: seeded.code,
    );
    final ownerAuth = _readerAuth(
      uid: _ownerUid,
      name: _ownerName,
      email: _ownerEmail,
    );
    final joinerAuth = _readerAuth(
      uid: _joinerUid,
      name: _joinerName,
      email: _joinerEmail,
    );

    await _openSignedIn(tester, seeded.db, ownerAuth);
    await _openMembers(tester, _groupName);
    await waitFor(tester, find.text('Members · 2'));
    expect(find.text('0 read today'), findsOneWidget);
    expect(find.text('Not yet today'), findsNWidgets(2));
    expect(find.text(_joinerName), findsOneWidget);

    await _openSignedIn(tester, seeded.db, joinerAuth);
    await _openMembers(tester, _groupName);
    await waitFor(tester, find.text('Members · 2'));
    expect(find.text('0 read today'), findsOneWidget);
    expect(find.text('Not yet today'), findsNWidgets(2));
    expect(find.text(_ownerName), findsOneWidget);

    // The owner marks today's Reading in the Group's plan.
    await _openSignedIn(tester, seeded.db, ownerAuth);
    await _openSharedPlan(tester, _groupName);
    await tap(tester, find.text('I read this with the group'));
    await waitFor(tester, find.text("You're in step with your group."));

    final todayKey = seeded.todayKey;
    final ownerEntry = await seeded.db
        .collection('groups')
        .doc(seeded.groupId)
        .collection('progress')
        .doc(todayKey)
        .collection('entries')
        .doc(_ownerUid)
        .get();
    expect(ownerEntry.exists, isTrue);
    expect(ownerEntry.data()?['count'], 1);

    // The joiner sees the owner as read today, the count, and the plan naming
    // the owner.
    await _openSignedIn(tester, seeded.db, joinerAuth);
    await _openMembers(tester, _groupName);
    await waitFor(tester, find.text('1 read today'));
    expect(find.text('Read today'), findsOneWidget);
    expect(find.text('Not yet today'), findsOneWidget);
    expect(find.text(_ownerName), findsOneWidget);

    await _openSignedIn(tester, seeded.db, joinerAuth);
    await _openSharedPlan(tester, _groupName);
    await waitFor(tester, find.text('Alex have read'));
  });

  testWidgets('a link while signed in opens the join page over no Check-in',
      (tester) async {
    final seeded = await _seedGroup();
    final joinerAuth = _readerAuth(
      uid: _joinerUid,
      name: _joinerName,
      email: _joinerEmail,
    );
    final handler = await _pumpApp(tester, seeded.db, joinerAuth);
    await handler.handleUri(
      Uri.parse(JoinCodeService.shareLink(seeded.code)),
    );
    await waitFor(tester, find.byKey(JoinCodeKeys.previewCard));
    expect(
      find.descendant(
        of: find.byKey(JoinCodeKeys.previewCard),
        matching: find.text(_groupName),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(JoinCodeKeys.previewCard),
        matching: find.text('1 member'),
      ),
      findsOneWidget,
    );

    // Long enough for Today to load and the Check-in to have opened.
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(CheckInPage), findsNothing);
    expect(find.byKey(JoinCodeKeys.codeField).hitTestable(), findsOneWidget);

    await tap(tester, find.byKey(JoinCodeKeys.confirmButton));
    await _waitForGone(tester, find.byType(JoinByCodePage));
    final joined =
        await seeded.db.collection('groups').doc(seeded.groupId).get();
    expect(joined.data()?['memberCount'], 2);
    final membership = await seeded.db
        .collection('groups')
        .doc(seeded.groupId)
        .collection('members')
        .doc(_joinerUid)
        .get();
    expect(membership.exists, isTrue);
    expect(membership.data()?['joinCode'], seeded.code);
  });

  testWidgets('a link while signed out opens after logging in', (tester) async {
    final seeded = await _seedGroup();
    final joinerAuth = _readerAuth(
      uid: _joinerUid,
      name: _joinerName,
      email: _joinerEmail,
      signedIn: false,
    );
    final handler = await _pumpApp(tester, seeded.db, joinerAuth);
    await waitFor(tester, find.text('I already have an account'));
    await handler.handleUri(
      Uri.parse(JoinCodeService.shareLink(seeded.code)),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(JoinByCodePage), findsNothing);
    expect(handler.heldCode.value, seeded.code);

    await tap(tester, find.text('I already have an account'));
    await waitFor(tester, find.byKey(const Key('loginEmailField')));
    await _enterText(
      tester,
      find.byKey(const Key('loginEmailField')),
      _joinerEmail,
    );
    await _enterText(
      tester,
      find.byKey(const Key('loginPasswordField')),
      'password',
    );
    await tap(tester, find.text('Log in'));

    await waitFor(tester, find.byKey(JoinCodeKeys.previewCard));
    expect(
      find.descendant(
        of: find.byKey(JoinCodeKeys.previewCard),
        matching: find.text(_groupName),
      ),
      findsOneWidget,
    );
    expect(handler.heldCode.value, isNull);
    expect(find.byType(CheckInPage), findsNothing);
    expect(find.byKey(JoinCodeKeys.codeField).hitTestable(), findsOneWidget);

    await tap(tester, find.byKey(JoinCodeKeys.confirmButton));
    await _waitForGone(tester, find.byType(JoinByCodePage));
    final joined =
        await seeded.db.collection('groups').doc(seeded.groupId).get();
    expect(joined.data()?['memberCount'], 2);
    final membership = await seeded.db
        .collection('groups')
        .doc(seeded.groupId)
        .collection('members')
        .doc(_joinerUid)
        .get();
    expect(membership.exists, isTrue);
    expect(membership.data()?['joinCode'], seeded.code);
  });

  testWidgets('a link while signed out opens after signing up', (tester) async {
    final seeded = await _seedGroup();
    final joinerAuth = MockFirebaseAuth(signedIn: false);
    final handler = await _pumpApp(tester, seeded.db, joinerAuth);
    await waitFor(tester, find.text('Start Reading'));
    await handler.handleUri(
      Uri.parse(JoinCodeService.shareLink(seeded.code)),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(JoinByCodePage), findsNothing);
    expect(handler.heldCode.value, seeded.code);

    await tap(tester, find.text('Create an account'));
    await waitFor(tester, find.text('Sign up with email'));
    await tap(tester, find.text('Sign up with email'));
    await waitFor(tester, find.byKey(const Key('signupEmailField')));
    await _enterText(
      tester,
      find.byType(TextFormField).first,
      'Riley Sample',
    );
    await _enterText(
      tester,
      find.byKey(const Key('signupEmailField')),
      'riley.sample@example.com',
    );
    await _enterText(
      tester,
      find.byKey(const Key('signupPasswordField')),
      'password',
    );
    await tap(tester, find.text('Create account'));

    await waitFor(tester, find.byKey(JoinCodeKeys.previewCard));
    expect(
      find.descendant(
        of: find.byKey(JoinCodeKeys.previewCard),
        matching: find.text(_groupName),
      ),
      findsOneWidget,
    );
    expect(handler.heldCode.value, isNull);
    expect(find.byType(CheckInPage), findsNothing);
    expect(find.byKey(JoinCodeKeys.codeField).hitTestable(), findsOneWidget);

    await tap(tester, find.byKey(JoinCodeKeys.confirmButton));
    await _waitForGone(tester, find.byType(JoinByCodePage));
    final newUid = joinerAuth.currentUser!.uid;
    final joined =
        await seeded.db.collection('groups').doc(seeded.groupId).get();
    expect(joined.data()?['memberCount'], 2);
    final membership = await seeded.db
        .collection('groups')
        .doc(seeded.groupId)
        .collection('members')
        .doc(newUid)
        .get();
    expect(membership.exists, isTrue);
    expect(membership.data()?['name'], 'Riley Sample');
    expect(membership.data()?['joinCode'], seeded.code);
  });

  testWidgets('a changed code stops the old code working', (tester) async {
    final seeded = await _seedGroup();
    final ownerAuth = _readerAuth(
      uid: _ownerUid,
      name: _ownerName,
      email: _ownerEmail,
    );
    final joinerAuth = _readerAuth(
      uid: _joinerUid,
      name: _joinerName,
      email: _joinerEmail,
    );

    await _openSignedIn(tester, seeded.db, ownerAuth);
    final oldCode = await _openInvitePeopleCode(tester, _groupName);
    expect(oldCode, seeded.code);

    await tap(tester, find.byKey(JoinCodeKeys.regenerateButton));
    await waitFor(tester, find.text('Regenerate'));
    await tap(tester, find.text('Regenerate'));
    await waitFor(
      tester,
      find.text('New code generated — the old one no longer works'),
    );
    final newCode =
        tester.widget<Text>(find.byKey(JoinCodeKeys.codeText)).data ?? '';
    expect(newCode, isNot(oldCode));
    expect(newCode.length, JoinCodeService.codeLength);
    final savedCode = await seeded.db
        .collection('groups')
        .doc(seeded.groupId)
        .collection(JoinCodeService.privateCollection)
        .doc(JoinCodeService.codeDocId)
        .get();
    expect(savedCode.data()?['code'], newCode);
    final oldLookup = await seeded.db
        .collection(JoinCodeService.collection)
        .doc(oldCode)
        .get();
    expect(oldLookup.exists, isFalse);

    await _openSignedIn(tester, seeded.db, joinerAuth);
    await tap(tester, find.text('Circle'));
    await waitFor(tester, find.text('Have a code?'));
    await tap(tester, find.text('Have a code?'));
    await waitFor(tester, find.byKey(JoinCodeKeys.codeField));
    await _findCode(tester, oldCode);
    await waitFor(tester, find.byKey(JoinCodeKeys.errorText));
    expect(
      find.text(
          "We couldn't find a group with that code. Check it and try again."),
      findsOneWidget,
    );
    expect(find.byKey(JoinCodeKeys.previewCard), findsNothing);
    final group =
        await seeded.db.collection('groups').doc(seeded.groupId).get();
    expect(group.data()?['memberCount'], 1);
    final membership = await seeded.db
        .collection('groups')
        .doc(seeded.groupId)
        .collection('members')
        .doc(_joinerUid)
        .get();
    expect(membership.exists, isFalse);

    await _findCode(tester, newCode);
    await waitFor(tester, find.byKey(JoinCodeKeys.previewCard));
    expect(
      find.descendant(
        of: find.byKey(JoinCodeKeys.previewCard),
        matching: find.text(_groupName),
      ),
      findsOneWidget,
    );
  });
}
