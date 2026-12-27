import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bible_read/models/group_call_schedule.dart';
import 'package:bible_read/services/error_logger.dart';
import 'package:bible_read/services/group_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeFirebaseFirestore firestore;
  late GroupService service;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    service = GroupService(firestore: firestore);
    ErrorLogger.muteForTest = true;
  });

  test('updateCallSchedule persists the roster and enabled flag', () async {
    await firestore.collection('groups').doc('g1').set({
      'name': 'Study',
      'ownerUid': 'u1',
    });

    const schedule = GroupCallSchedule(
      slots: {
        DateTime.tuesday: CallerSlot(
          time: TimeOfDay(hour: 19, minute: 0),
          callerUid: 'u2',
        ),
      },
    );

    await service.updateCallSchedule(groupId: 'g1', schedule: schedule);

    final doc = await firestore.collection('groups').doc('g1').get();
    expect(doc.data()?['callRemindersEnabled'], isTrue);
    expect(
      GroupCallSchedule.fromMap(doc.data()?['callSchedule']),
      equals(schedule),
    );
  });

  test('updateCallSchedule clears the enabled flag for an empty roster',
      () async {
    await firestore.collection('groups').doc('g1').set({
      'name': 'Study',
      'ownerUid': 'u1',
      'callRemindersEnabled': true,
    });

    await service.updateCallSchedule(
      groupId: 'g1',
      schedule: GroupCallSchedule.empty,
    );

    final doc = await firestore.collection('groups').doc('g1').get();
    expect(doc.data()?['callRemindersEnabled'], isFalse);
    expect(
        GroupCallSchedule.fromMap(doc.data()?['callSchedule']).isEmpty, isTrue);
  });
}
