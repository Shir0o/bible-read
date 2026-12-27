import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bible_read/models/group_member_role.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('reads caller check-in agreement from the member document', () async {
    final firestore = FakeFirebaseFirestore();
    await firestore
        .collection('groups')
        .doc('g1')
        .collection('members')
        .doc('u1')
        .set({
      'uid': 'u1',
      'role': 'member',
      'name': 'Ada',
      'callerCheckIn': true,
    });
    await firestore
        .collection('groups')
        .doc('g1')
        .collection('members')
        .doc('u2')
        .set({'uid': 'u2', 'role': 'member', 'name': 'Ben'});

    final optIn = await firestore
        .collection('groups')
        .doc('g1')
        .collection('members')
        .doc('u1')
        .get();
    final optOut = await firestore
        .collection('groups')
        .doc('g1')
        .collection('members')
        .doc('u2')
        .get();

    expect(GroupMemberRole.fromFirestore(optIn).callerCheckIn, isTrue);
    expect(GroupMemberRole.fromFirestore(optOut).callerCheckIn, isFalse);
  });
}
