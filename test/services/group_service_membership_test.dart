import 'dart:async';

import 'package:bible_read/services/error_logger.dart';
import 'package:bible_read/services/group_service.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

/// Runs [onLeft] as soon as the membership is gone.
class _WatchedGroupService extends GroupService {
  _WatchedGroupService({required super.firestore, required this.onLeft});

  final Future<void> Function() onLeft;

  @override
  Future<void> removeMembership({
    required String groupId,
    required String uid,
  }) async {
    await super.removeMembership(groupId: groupId, uid: uid);
    await onLeft();
  }
}

class _StuckGroupService extends GroupService {
  _StuckGroupService({required super.firestore});

  @override
  Future<void> removeMembership({
    required String groupId,
    required String uid,
  }) async =>
      throw Exception('refused');
}

void main() {
  const uid = 'leaver';
  const summary = 'groups/g1/progressSummary/data/entries/$uid';
  const entry = 'groups/g1/progress/2026-01-01/entries/$uid';
  const feedEntry = 'groups/g1/read_log/2026-01-01/entries/$uid';
  const records = [summary, entry, '$entry/items/0', feedEntry];
  const othersEntry = 'groups/g1/progress/2026-01-01/entries/owner';

  late StreamController<Map<String, dynamic>?> auth;

  setUp(() {
    ErrorLogger.muteForTest = true;
    auth = StreamController<Map<String, dynamic>?>();
  });
  tearDown(() {
    ErrorLogger.resetForTest();
    unawaited(auth.close());
  });

  Future<bool> exists(FakeFirebaseFirestore firestore, String path) async =>
      (await firestore.doc(path).get()).exists;

  Future<void> seed(
    FakeFirebaseFirestore firestore, {
    int? memberCount = 2,
  }) async {
    await firestore.doc('groups/g1').set({
      'ownerUid': 'owner',
      if (memberCount != null) 'memberCount': memberCount,
    });
    for (final id in ['owner', uid]) {
      await firestore.doc('groups/g1/members/$id').set({'uid': id});
    }
    for (final path in records) {
      await firestore.doc(path).set({'uid': uid, 'groupId': 'g1'});
    }
    await firestore.doc(othersEntry).set({'uid': 'owner', 'groupId': 'g1'});
  }

  test('leaving finds the reader\'s records while they may be read', () async {
    // Mirrors firestore.rules: a feed entry has no readable items, and a
    // reader who has left (signed in here) may delete but not look.
    final firestore =
        FakeFirebaseFirestore(authObject: auth.stream, securityRules: '''
service cloud.firestore {
  match /databases/{database}/documents {
    match /groups/{id} { allow read, write: if true; }
    match /groups/{id}/members/{m} { allow read, write: if true; }
    match /groups/{id}/progressSummary/{d}/entries/{e} {
      allow read: if request.auth == null;
      allow write: if true;
    }
    match /groups/{id}/progress/{d} { allow read: if request.auth == null; }
    match /groups/{id}/progress/{d}/entries/{e} {
      allow read: if request.auth == null;
      allow write: if true;
    }
    match /groups/{id}/progress/{d}/entries/{e}/items/{i} {
      allow read: if request.auth == null;
      allow write: if true;
    }
    match /groups/{id}/read_log/{d}/entries/{e} {
      allow read: if request.auth == null;
      allow write: if true;
    }
    match /groups/{id}/read_log/{d}/entries/{e}/items/{i} {
      allow read: if false;
      allow write: if true;
    }
  }
}
''');
    await seed(firestore);
    // The fake refuses a listing only when it has something in it.
    await firestore.doc('$feedEntry/items/0').set({});
    final service = _WatchedGroupService(
      firestore: firestore,
      onLeft: () async {
        auth.add({'uid': uid});
        await pumpEventQueue();
      },
    );

    await service.leaveGroup(groupId: 'g1', uid: uid);

    auth.add(null);
    await pumpEventQueue();
    for (final path in records) {
      expect(await exists(firestore, path), isFalse, reason: path);
    }
    expect(await exists(firestore, othersEntry), isTrue);
  });

  test('a reader who could not leave keeps their records', () async {
    final firestore = FakeFirebaseFirestore();
    await seed(firestore);

    await expectLater(
      _StuckGroupService(firestore: firestore)
          .leaveGroup(groupId: 'g1', uid: uid),
      throwsException,
    );

    for (final path in records) {
      expect(await exists(firestore, path), isTrue, reason: path);
    }
  });

  test('a plain member joins and leaves a group without a count', () async {
    // Only an owner or admin may write a missing count or see the roster
    // before joining.
    final firestore =
        FakeFirebaseFirestore(authObject: auth.stream, securityRules: '''
service cloud.firestore {
  match /databases/{database}/documents {
    match /groups/{id} {
      allow read: if true;
      allow write: if request.auth == null;
    }
    match /groups/{id}/members/{m} { allow read, write: if true; }
    match /groups/{id}/joinRequests/{r} { allow read, write: if true; }
    match /{path=**} { allow read: if true; }
  }
}
''');
    await firestore.doc('groups/g1').set({'ownerUid': 'owner'});
    auth.add({'uid': uid});
    await pumpEventQueue();
    final service = GroupService(firestore: firestore);
    final member = firestore.doc('groups/g1/members/$uid');

    await service.joinGroup(groupId: 'g1', uid: uid, name: 'Reader');
    expect((await member.get()).exists, isTrue);

    await service.leaveGroup(groupId: 'g1', uid: uid);
    expect((await member.get()).exists, isFalse);
    expect(
      (await firestore.doc('groups/g1').get()).data(),
      isNot(contains('memberCount')),
    );
  });

  test('leaving never takes a wrong count below zero', () async {
    final firestore = FakeFirebaseFirestore();
    await seed(firestore, memberCount: 0);

    await GroupService(firestore: firestore)
        .leaveGroup(groupId: 'g1', uid: uid);

    expect((await firestore.doc('groups/g1').get()).data()?['memberCount'], 0);
    expect(
        (await firestore.doc('groups/g1/members/$uid').get()).exists, isFalse);
  });
}
