import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/src/pigeon/mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bible_read/models/group.dart';
import 'package:bible_read/pages/group_members_page.dart';
import 'package:bible_read/services/error_logger.dart';
import 'package:bible_read/services/group_service.dart';
import 'package:bible_read/services/join_code_service.dart';
import 'package:bible_read/services/nudge_service.dart';
import 'package:bible_read/services/vibration_service.dart';

class _NoopVibrationService extends VibrationService {
  @override
  Future<void> lightImpact() async {}

  @override
  Future<void> mediumImpact() async {}
}

class _FailingJoinCodeService extends JoinCodeService {
  _FailingJoinCodeService({super.firestore});

  @override
  Future<String> regenerate(String groupId) async =>
      throw StateError('offline');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();

  setUpAll(() async {
    await Firebase.initializeApp();
  });

  const oldCode = 'ABCDEF';
  const box = Key('group_members_change_code');
  late FakeFirebaseFirestore firestore;

  setUp(() async {
    ErrorLogger.muteForTest = true;
    firestore = FakeFirebaseFirestore();
    final group = firestore.collection('groups').doc('g1');
    await group.set({'name': 'Study', 'ownerUid': 'u1', 'isPublic': false});
    await group.collection('members').doc('u1').set({
      'uid': 'u1',
      'name': 'Olivia',
      'role': 'owner',
    });
    await group.collection('members').doc('u2').set({
      'uid': 'u2',
      'name': 'Mona',
      'role': 'member',
    });
    await group.collection('private').doc('code').set({'code': oldCode});
    await firestore.collection('joinCodes').doc(oldCode).set({'groupId': 'g1'});
  });

  Future<void> openRemoveDialog(
    WidgetTester tester, {
    bool openedAsPublic = false,
    JoinCodeService? joinCodeService,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: GroupMembersPage(
          group: Group(
            id: 'g1',
            name: 'Study',
            ownerUid: 'u1',
            isPublic: openedAsPublic,
          ),
          groupService: GroupService(
            firestore: firestore,
            joinCodeService: joinCodeService,
          ),
          nudgeService: NudgeService(firestore: firestore),
          auth: MockFirebaseAuth(
            mockUser: MockUser(uid: 'u1', displayName: 'Olivia'),
            signedIn: true,
          ),
          vibrationService: _NoopVibrationService(),
          currentDate: DateTime(2026, 3, 4),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    final manage = find.byTooltip('Manage Mona');
    await tester.ensureVisible(manage);
    await tester.tap(manage);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove from group'));
    await tester.pumpAndSettle();
    expect(find.text('Remove member?'), findsOneWidget);
  }

  Future<void> confirm(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(TextButton, 'Remove'));
    await tester.pumpAndSettle();
  }

  Future<bool> isMember() async =>
      (await firestore.doc('groups/g1/members/u2').get()).exists;

  Future<String?> currentCode() async =>
      (await firestore.doc('groups/g1/private/code').get()).data()?['code']
          as String?;

  Future<bool> oldCodeResolves() async =>
      (await firestore.doc('joinCodes/$oldCode').get()).exists;

  testWidgets('removing from a private group changes the code by default',
      (tester) async {
    await openRemoveDialog(tester);
    expect(tester.widget<CheckboxListTile>(find.byKey(box)).value, isTrue);

    await confirm(tester);

    expect(await isMember(), isFalse);
    expect(await currentCode(), isNot(oldCode));
    expect(await oldCodeResolves(), isFalse);
    expect(
      find.text('New code generated — the old one no longer works'),
      findsOneWidget,
    );
  });

  testWidgets('unticking the box keeps the code', (tester) async {
    await openRemoveDialog(tester);
    await tester.tap(find.byKey(box));
    await tester.pumpAndSettle();
    expect(tester.widget<CheckboxListTile>(find.byKey(box)).value, isFalse);

    await confirm(tester);

    expect(await isMember(), isFalse);
    expect(await currentCode(), oldCode);
    expect(await oldCodeResolves(), isTrue);
  });

  testWidgets('cancelling keeps the member and the code', (tester) async {
    await openRemoveDialog(tester);
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();

    expect(await isMember(), isTrue);
    expect(await currentCode(), oldCode);
  });

  testWidgets('a public group is not offered a new code', (tester) async {
    await firestore.doc('groups/g1').update({'isPublic': true});
    await openRemoveDialog(tester, openedAsPublic: true);
    expect(find.byKey(box), findsNothing);

    await confirm(tester);

    expect(await isMember(), isFalse);
    expect(await currentCode(), oldCode);
  });

  testWidgets('a group made private since the page opened offers a new code',
      (tester) async {
    await openRemoveDialog(tester, openedAsPublic: true);
    expect(find.byKey(box), findsOneWidget);
  });

  testWidgets('a failed code change says the member is still removed',
      (tester) async {
    await openRemoveDialog(
      tester,
      joinCodeService: _FailingJoinCodeService(firestore: firestore),
    );
    await confirm(tester);

    expect(await isMember(), isFalse);
    expect(await currentCode(), oldCode);
    expect(
      find.textContaining('Member removed, but the join code'),
      findsOneWidget,
    );
  });
}
