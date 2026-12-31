import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bible_read/services/error_logger.dart';
import 'package:bible_read/services/usage_event_service.dart';
import 'package:bible_read/services/user_preferences_service.dart';
import 'package:bible_read/models/user_preferences.dart';
import 'package:bible_read/theme/breakpoints.dart';

class _ThrowingFirestore extends FakeFirebaseFirestore {
  @override
  CollectionReference<Map<String, dynamic>> collection(String path) {
    throw Exception('offline');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeFirebaseFirestore firestore;
  late UsageEventService service;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    service = UsageEventService(firestore: firestore);
    ErrorLogger.muteForTest = true;
  });

  test('records one app-open document per reader per day by default', () async {
    final date = DateTime(2026, 3, 4);
    await service.recordAppOpen(uid: 'u1', date: date);
    await service.recordAppOpen(uid: 'u1', date: date);

    final snap = await firestore
        .collection('users')
        .doc('u1')
        .collection('app_opens')
        .get();
    expect(snap.docs, hasLength(1));
    expect(snap.docs.first.id, '2026-03-04');
    expect(snap.docs.first.data()['opened'], isTrue);
    expect(snap.docs.first.data()['date'], '2026-03-04');
  });

  test('records a separate document for each day', () async {
    await service.recordAppOpen(uid: 'u1', date: DateTime(2026, 3, 4));
    await service.recordAppOpen(uid: 'u1', date: DateTime(2026, 3, 5));

    final snap = await firestore
        .collection('users')
        .doc('u1')
        .collection('app_opens')
        .get();
    expect(snap.docs.map((d) => d.id),
        unorderedEquals(['2026-03-04', '2026-03-05']));
  });

  test('marks a day the website was opened, whatever is opened next', () async {
    addTearDown(() => Breakpoints.debugWeb = null);
    Future<Map<String, dynamic>?> stored() async =>
        (await firestore.doc('users/u1/app_opens/2026-03-04').get()).data();

    await service.recordAppOpen(uid: 'u1', date: DateTime(2026, 3, 4));
    expect(await stored(), isNot(contains('web')));

    Breakpoints.debugWeb = true;
    await service.recordAppOpen(uid: 'u1', date: DateTime(2026, 3, 4));
    Breakpoints.debugWeb = false;
    await service.recordAppOpen(uid: 'u1', date: DateTime(2026, 3, 4));
    expect(await stored(), containsPair('web', true));
  });

  test('skips recording when the reader opted out', () async {
    final prefsService = UserPreferencesService(firestore: firestore);
    await prefsService.updatePreferences(
      'u1',
      const UserPreferences(usageMeasurementEnabled: false),
    );

    await service.recordAppOpen(uid: 'u1', date: DateTime(2026, 3, 4));

    final snap = await firestore
        .collection('users')
        .doc('u1')
        .collection('app_opens')
        .get();
    expect(snap.docs, isEmpty);
  });

  test('records again after the reader turns usage measurement back on',
      () async {
    final prefsService = UserPreferencesService(firestore: firestore);
    await prefsService.updatePreferences(
      'u1',
      const UserPreferences(usageMeasurementEnabled: false),
    );
    await service.recordAppOpen(uid: 'u1', date: DateTime(2026, 3, 4));
    await prefsService.updatePreferences(
      'u1',
      const UserPreferences(usageMeasurementEnabled: true),
    );
    await service.recordAppOpen(uid: 'u1', date: DateTime(2026, 3, 5));

    final snap = await firestore
        .collection('users')
        .doc('u1')
        .collection('app_opens')
        .get();
    expect(snap.docs.map((d) => d.id), ['2026-03-05']);
  });

  test('never throws when the write or preference read fails', () async {
    final failing = UsageEventService(firestore: _ThrowingFirestore());
    await expectLater(
      failing.recordAppOpen(uid: 'u1', date: DateTime(2026, 3, 4)),
      completes,
    );
  });
}
