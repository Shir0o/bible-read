import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/src/pigeon/mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bible_read/pages/home_page.dart';
import 'package:bible_read/services/error_logger.dart';
import 'package:bible_read/services/group_service.dart';
import 'package:bible_read/services/vibration_service.dart';

import '../helpers/mock_lottie_http_client.dart';

class _NoopVibrationService extends VibrationService {
  @override
  Future<void> lightImpact() async {}

  @override
  Future<void> mediumImpact() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();

  setUpAll(() async {
    await Firebase.initializeApp();
    setupLottieHttpOverrides();
  });
  tearDownAll(resetHttpOverrides);

  setUp(() {
    ErrorLogger.muteForTest = true;
  });

  final today = DateTime(2026, 3, 4, 9); // Wednesday

  Future<FakeFirebaseFirestore> seedFirestore({
    required String callerUid,
  }) async {
    final firestore = FakeFirebaseFirestore();
    final dateKey = '2026-03-04';
    await firestore
        .collection('users')
        .doc('u1')
        .collection('reading')
        .doc(dateKey)
        .set({'read': true});
    await firestore.collection('groups').doc('g1').set({
      'name': 'Study',
      'ownerUid': 'u1',
      'isPublic': false,
      'callRemindersEnabled': true,
    });
    await firestore
        .collection('groups')
        .doc('g1')
        .collection('private')
        .doc('callSchedule')
        .set({
      '${today.weekday}': {'time': '19:00', 'callerUid': callerUid},
    });
    await firestore
        .collection('groups')
        .doc('g1')
        .collection('members')
        .doc('u1')
        .set({'uid': 'u1', 'name': 'Owner', 'role': 'owner'});
    await firestore
        .collection('groups')
        .doc('g1')
        .collection('schedule')
        .doc(dateKey)
        .set({
      'chapters': ['John 3'],
    });
    return firestore;
  }

  testWidgets(
      'shows the caller card on Home when the reader is today\'s caller',
      (tester) async {
    final firestore = await seedFirestore(callerUid: 'u1');
    final auth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'u1', displayName: 'Owner'),
      signedIn: true,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: HomePage(
          firestore: firestore,
          auth: auth,
          groupService: GroupService(firestore: firestore),
          vibrationService: _NoopVibrationService(),
          dateProvider: () => today,
          enableDriftAnimation: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('caller-today-card')), findsOneWidget);
    expect(find.text("You're the caller today"), findsOneWidget);
    expect(find.text('John 3'), findsWidgets);
  });

  testWidgets('hides the caller card when the reader is not today\'s caller',
      (tester) async {
    final firestore = await seedFirestore(callerUid: 'u2');
    final auth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'u1', displayName: 'Owner'),
      signedIn: true,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: HomePage(
          firestore: firestore,
          auth: auth,
          groupService: GroupService(firestore: firestore),
          vibrationService: _NoopVibrationService(),
          dateProvider: () => today,
          enableDriftAnimation: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('caller-today-card')), findsNothing);
  });
}
