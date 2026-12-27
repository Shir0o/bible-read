import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bible_read/services/caller_activity_service.dart';
import 'package:bible_read/services/error_logger.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeFirebaseFirestore firestore;
  late CallerActivityService service;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    service = CallerActivityService(firestore: firestore);
    ErrorLogger.muteForTest = true;
  });

  test('recordOpen writes one idempotent document per caller per day',
      () async {
    final date = DateTime(2026, 3, 4);
    await service.recordOpen(groupId: 'g1', uid: 'u1', date: date);
    await service.recordOpen(groupId: 'g1', uid: 'u1', date: date);

    final snap = await firestore
        .collection('groups')
        .doc('g1')
        .collection('callerActivity')
        .get();
    expect(snap.docs, hasLength(1));
    expect(snap.docs.first.id, '2026-03-04_u1_open');
    expect(snap.docs.first.data()['uid'], 'u1');
    expect(snap.docs.first.data()['type'], 'open');
    expect(snap.docs.first.data()['date'], '2026-03-04');
  });

  test('recordCopy records a distinct copy event', () async {
    final date = DateTime(2026, 3, 4);
    await service.recordCopy(groupId: 'g1', uid: 'u1', date: date);

    final snap = await firestore
        .collection('groups')
        .doc('g1')
        .collection('callerActivity')
        .get();
    expect(snap.docs, hasLength(1));
    expect(snap.docs.first.data()['type'], 'copy');
  });

  test('recordShare appends one document per share', () async {
    final date = DateTime(2026, 3, 4);
    await service.recordShare(groupId: 'g1', uid: 'u1', date: date);
    await service.recordShare(groupId: 'g1', uid: 'u1', date: date);

    final snap = await firestore
        .collection('groups')
        .doc('g1')
        .collection('callerActivity')
        .get();
    expect(snap.docs, hasLength(2));
    expect(snap.docs.every((d) => d.data()['type'] == 'share'), isTrue);
  });
}
