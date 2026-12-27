import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bible_read/services/private_user_data_service.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late PrivateUserDataService service;
  const uid = 'u1';

  setUp(() {
    firestore = FakeFirebaseFirestore();
    service = PrivateUserDataService(firestore: firestore);
  });

  Future<DocumentSnapshot<Map<String, dynamic>>> profile() => firestore
      .collection('users')
      .doc(uid)
      .collection('private')
      .doc('profile')
      .get();

  test('saveEmail stores a normalized email only in the private profile',
      () async {
    await service.saveEmail(uid, ' Reader@Example.COM ');

    final snap = await profile();
    expect(snap.exists, isTrue);
    expect(snap.data()?['email'], 'reader@example.com');
    expect(snap.data()?['emailUpdatedAt'], isA<Timestamp>());

    final user = await firestore.collection('users').doc(uid).get();
    expect(user.exists, isFalse);
  });

  test('saveTimeZone stores the IANA timezone in the private profile',
      () async {
    await service.saveTimeZone(uid, 'America/Los_Angeles');
    final data = (await profile()).data();
    expect(data?['timeZone'], 'America/Los_Angeles');
    expect(data?['timeZoneUpdatedAt'], isA<Timestamp>());
  });

  test('saveLanguage stores the app language in the private profile', () async {
    await service.saveLanguage(uid, 'es');
    expect((await profile()).data()?['language'], 'es');
  });

  test('saveFcmToken and clearFcmToken manage the private token', () async {
    await service.saveFcmToken(uid, 'token-123');
    expect((await profile()).data()?['fcmToken'], 'token-123');

    await service.clearFcmToken(uid);
    final data = (await profile()).data();
    expect(data?['fcmToken'], isNull);
    expect(data?['fcmTokenUpdatedAt'], isA<Timestamp>());
  });

  test('migrateLegacyFields moves email/fcmToken off the root profile',
      () async {
    await firestore.collection('users').doc(uid).set({
      'name': 'Reader',
      'email': 'Legacy@Example.com',
      'fcmToken': 'legacy-token',
    });

    await service.migrateLegacyFields(uid);

    final user = await firestore.collection('users').doc(uid).get();
    expect(user.data()?.containsKey('email'), isFalse);
    expect(user.data()?.containsKey('fcmToken'), isFalse);
    expect(user.data()?['name'], 'Reader');

    final privateData = (await profile()).data();
    expect(privateData?['email'], 'legacy@example.com');
    expect(privateData?['fcmToken'], 'legacy-token');
  });
}
