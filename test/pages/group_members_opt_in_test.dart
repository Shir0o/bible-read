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
import 'package:bible_read/services/nudge_service.dart';
import 'package:bible_read/services/vibration_service.dart';

class _NoopVibrationService extends VibrationService {
  @override
  Future<void> lightImpact() async {}

  @override
  Future<void> mediumImpact() async {}
}

class _FailingGroupService extends GroupService {
  _FailingGroupService({super.firestore});

  @override
  Future<void> setCallerCheckIn({
    required String groupId,
    required String uid,
    required bool enabled,
  }) async {
    throw StateError('offline');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();

  setUpAll(() async {
    await Firebase.initializeApp();
  });

  late FakeFirebaseFirestore firestore;
  const group = Group(id: 'g1', name: 'Study', ownerUid: 'u1');

  setUp(() async {
    ErrorLogger.muteForTest = true;
    firestore = FakeFirebaseFirestore();
    await firestore.collection('groups').doc('g1').set({
      'name': 'Study',
      'ownerUid': 'u1',
      'isPublic': false,
    });
    final members =
        firestore.collection('groups').doc('g1').collection('members');
    await members.doc('u1').set({
      'uid': 'u1',
      'name': 'Olivia',
      'role': 'owner',
    });
    await members.doc('u2').set({
      'uid': 'u2',
      'name': 'Mona',
      'role': 'member',
    });
  });

  Future<void> pumpPage(WidgetTester tester, GroupService service) async {
    await tester.pumpWidget(
      MaterialApp(
        home: GroupMembersPage(
          group: group,
          groupService: service,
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
  }

  testWidgets('member turns on caller check-in for themselves', (tester) async {
    final service = GroupService(firestore: firestore);
    await pumpPage(tester, service);

    final switchFinder = find.byKey(const Key('group-members-caller-checkin'));
    expect(switchFinder, findsOneWidget);
    expect(find.text('Caller check-in'), findsOneWidget);
    SwitchListTile tile() => tester.widget<SwitchListTile>(switchFinder);
    expect(tile().value, isFalse);

    await tester.tap(switchFinder);
    await tester.pumpAndSettle();

    expect(tile().value, isTrue);
    final member = await firestore
        .collection('groups')
        .doc('g1')
        .collection('members')
        .doc('u1')
        .get();
    expect(member.data()?['callerCheckIn'], isTrue);
  });

  testWidgets('failed save rolls back the switch and shows an error',
      (tester) async {
    await pumpPage(tester, _FailingGroupService(firestore: firestore));

    final switchFinder = find.byKey(const Key('group-members-caller-checkin'));
    await tester.tap(switchFinder);
    await tester.pumpAndSettle();

    final tile = tester.widget<SwitchListTile>(switchFinder);
    expect(tile.value, isFalse);
    expect(
      find.text('Could not update caller check-in. Try again.'),
      findsOneWidget,
    );
  });
}
