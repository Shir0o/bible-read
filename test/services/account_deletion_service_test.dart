import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bible_read/services/account_deletion_service.dart';
import 'package:bible_read/services/error_logger.dart';

Future<DocumentSnapshot<Map<String, dynamic>>> _get(
  FakeFirebaseFirestore firestore,
  String path,
) =>
    firestore.doc(path).get();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeFirebaseFirestore firestore;
  late AccountDeletionService service;
  const uid = 'u1';

  setUp(() {
    ErrorLogger.muteForTest = true;
    SharedPreferences.setMockInitialValues({});
    firestore = FakeFirebaseFirestore();
    service = AccountDeletionService(firestore: firestore);
  });

  tearDown(() {
    ErrorLogger.resetForTest();
  });

  test('deleteUserData removes the complete user tree and personal root data',
      () async {
    final userDocs = [
      'users/$uid',
      'users/$uid/private/profile',
      'users/$uid/summary/data',
      'users/$uid/settings/general',
      'users/$uid/plan_progress/plan-1',
      'users/$uid/reading/2026-01-01',
      'users/$uid/reflections/2026-01-01',
      'users/$uid/bible_books/Genesis',
      'users/$uid/read_throughs/rt-1',
      'users/$uid/read_through_state/ot',
      'users/$uid/notificationPrefs/like',
      'users/$uid/notifications/n1',
      'users/$uid/nudges/u2',
      'users/$uid/friend_feed/2026-01-01/entries/$uid',
      'users/$uid/cache/c1',
    ];
    for (final path in userDocs) {
      await firestore.doc(path).set({
        'value': 1,
        if (path.endsWith('/entries/$uid')) 'uid': uid,
      });
    }
    await firestore.doc('custom_plans/plan-1').set({'userId': uid});
    await firestore.doc('custom_plans/plan-2').set({'userId': 'u2'});

    await firestore.doc('groups/g1').set({
      'ownerUid': 'other',
      'memberCount': 2,
    });
    await firestore
        .doc('groups/g1/members/$uid')
        .set({'uid': uid, 'role': 'member'});
    await firestore
        .doc('groups/g1/members/other')
        .set({'uid': 'other', 'role': 'owner'});
    await firestore.doc('groups/g1/read_log/2026-01-01/entries/$uid').set({
      'uid': uid,
      'likes': 0,
    });
    await firestore
        .doc('groups/g1/read_log/2026-01-01/entries/$uid/likes/$uid')
        .set({'uid': uid});
    await firestore
        .doc('groups/g1/read_log/2026-01-01/entries/other/likes/$uid')
        .set({'uid': uid, 'name': 'Reader'});
    await firestore
        .doc('groups/g1/read_log/2026-01-01/entries/other/likes/u2')
        .set({'uid': 'u2', 'name': 'Other'});
    await firestore.doc('groups/g1/progress/2026-01-01/entries/$uid').set({
      'uid': uid,
    });
    await firestore
        .doc('groups/g1/progress/2026-01-01/entries/$uid/items/ch1')
        .set({'done': true});
    await firestore.doc('groups/g1/progressSummary/data/entries/$uid').set({
      'uid': uid,
      'completed': 1,
    });

    await service.deleteUserData(uid);

    for (final path in userDocs) {
      expect((await _get(firestore, path)).exists, isFalse, reason: path);
    }
    expect((await _get(firestore, 'users/$uid')).exists, isFalse);
    expect((await _get(firestore, 'custom_plans/plan-1')).exists, isFalse);
    expect((await _get(firestore, 'custom_plans/plan-2')).exists, isTrue);
    expect((await _get(firestore, 'groups/g1/members/$uid')).exists, isFalse);
    expect((await _get(firestore, 'groups/g1/members/other')).exists, isTrue);
    expect((await _get(firestore, 'groups/g1')).data()?['memberCount'], 1);
    expect(
      (await _get(firestore, 'groups/g1/read_log/2026-01-01/entries/$uid'))
          .exists,
      isFalse,
    );
    expect(
      (await _get(
        firestore,
        'groups/g1/read_log/2026-01-01/entries/$uid/likes/$uid',
      ))
          .exists,
      isFalse,
    );
    expect(
      (await _get(firestore, 'groups/g1/progress/2026-01-01/entries/$uid'))
          .exists,
      isFalse,
    );
    expect(
      (await _get(
        firestore,
        'groups/g1/progress/2026-01-01/entries/$uid/items/ch1',
      ))
          .exists,
      isFalse,
    );
    expect(
      (await _get(firestore, 'groups/g1/progressSummary/data/entries/$uid'))
          .exists,
      isFalse,
    );
    // Likes the reader left on someone else's entry are removed too, while
    // another reader's likes stay put.
    expect(
      (await _get(firestore,
              'groups/g1/read_log/2026-01-01/entries/other/likes/$uid'))
          .exists,
      isFalse,
    );
    expect(
      (await _get(firestore,
              'groups/g1/read_log/2026-01-01/entries/other/likes/u2'))
          .exists,
      isTrue,
    );
  });

  test('documents only the server may delete do not block the rest', () async {
    // Mirrors firestore.rules: once signed in, the reader is denied the first
    // three. Seeding happens signed out.
    final auth = StreamController<Map<String, dynamic>?>();
    addTearDown(auth.close);
    firestore =
        FakeFirebaseFirestore(authObject: auth.stream, securityRules: '''
service cloud.firestore {
  match /databases/{database}/documents {
    match /users/{userId}/achievements/{id} {
      allow read: if true;
      allow write: if request.auth == null;
    }
    match /users/{userId}/friendships/{id} {
      allow read: if true;
      allow write: if request.auth == null;
    }
    match /groups/{id}/read_log/{date}/entries/{entryId}/likes/u2 {
      allow read: if true;
      allow write: if request.auth == null;
    }
    match /users/{userId} { allow read, write: if true; }
    match /users/{userId}/private/{id} { allow read, write: if true; }
    match /users/{userId}/reflections/{id} { allow read, write: if true; }
    match /groups/{id}/read_log/{date}/entries/{entryId} {
      allow read, write: if true;
    }
    match /groups/{id}/progress/{date}/entries/{entryId} {
      allow read, write: if true;
    }
  }
}
''');
    service = AccountDeletionService(firestore: firestore);

    const liked = 'groups/g1/read_log/2026-01-01/entries/$uid';
    const serverOnly = [
      'users/$uid/achievements/a1',
      'users/$uid/friendships/f1',
      '$liked/likes/u2',
    ];
    const deletable = [
      'users/$uid',
      'users/$uid/private/profile',
      'users/$uid/reflections/2026-01-01',
      'groups/g1/progress/2026-01-01/entries/$uid',
    ];
    for (final path in [...serverOnly, ...deletable, liked]) {
      await firestore.doc(path).set({
        if (path.endsWith('/entries/$uid')) 'uid': uid,
        if (path.endsWith('/likes/u2')) 'uid': 'u2',
      });
    }
    auth.add({'uid': uid});

    await service.deleteUserData(uid);

    for (final path in deletable) {
      expect((await _get(firestore, path)).exists, isFalse, reason: path);
    }
    // Kept whole so that the server still finds the Amens beneath it.
    expect((await _get(firestore, liked)).exists, isTrue);
  });

  test('deleteUserData transfers ownership of an owned group to a member',
      () async {
    await firestore.doc('users/$uid/private/profile').set({
      'email': 'reader@example.com',
    });
    await firestore.doc('groups/g2').set({
      'ownerUid': uid,
      'memberCount': 2,
    });
    await firestore
        .doc('groups/g2/members/$uid')
        .set({'uid': uid, 'role': 'owner'});
    await firestore
        .doc('groups/g2/members/u2')
        .set({'uid': 'u2', 'role': 'member'});

    await service.deleteUserData(uid);

    final group = await _get(firestore, 'groups/g2');
    expect(group.data()?['ownerUid'], 'u2');
    expect(group.data()?['memberCount'], 1);
    final newOwner = await _get(firestore, 'groups/g2/members/u2');
    expect(newOwner.data()?['role'], 'owner');
    expect((await _get(firestore, 'groups/g2/members/$uid')).exists, isFalse);
  });

  test('deleteUserData deletes an owned group with no other members', () async {
    await firestore.doc('groups/g3').set({
      'ownerUid': uid,
      'memberCount': 1,
    });
    await firestore
        .doc('groups/g3/members/$uid')
        .set({'uid': uid, 'role': 'owner'});

    await service.deleteUserData(uid);

    expect((await _get(firestore, 'groups/g3')).exists, isFalse);
  });

  test('clearLocalState clears prefs and schedules persistence cleanup',
      () async {
    SharedPreferences.setMockInitialValues({'daily_reminder_enabled': true});

    await service.clearLocalState();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), isEmpty);
    expect(
      prefs.getBool(AccountDeletionService.pendingFirestoreCacheClearKey) ??
          false,
      isFalse,
    );
  });

  test('clearOfflineCache clears or schedules only the Firestore cache',
      () async {
    SharedPreferences.setMockInitialValues({'keep_me': true});

    await service.clearOfflineCache();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('keep_me'), isTrue);
    expect(
      prefs.getBool(AccountDeletionService.pendingFirestoreCacheClearKey) ??
          false,
      isFalse,
    );
  });
}
