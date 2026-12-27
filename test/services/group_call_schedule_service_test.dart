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

  const schedule = GroupCallSchedule(
    slots: {
      DateTime.tuesday: CallerSlot(
        time: TimeOfDay(hour: 19, minute: 0),
        callerUid: 'u2',
      ),
    },
  );

  test('updateCallSchedule persists the roster in private/callSchedule',
      () async {
    await firestore.collection('groups').doc('g1').set({
      'name': 'Study',
      'ownerUid': 'u1',
    });

    await service.updateCallSchedule(groupId: 'g1', schedule: schedule);

    final root = await firestore.collection('groups').doc('g1').get();
    expect(root.data()?['callRemindersEnabled'], isTrue);
    expect(root.data()?.containsKey('callSchedule'), isFalse);
    final doc = await firestore
        .collection('groups')
        .doc('g1')
        .collection('private')
        .doc('callSchedule')
        .get();
    expect(GroupCallSchedule.fromMap(doc.data()), equals(schedule));
  });

  test(
      'updateCallSchedule clears the enabled flag and removes legacy root data',
      () async {
    await firestore.collection('groups').doc('g1').set({
      'name': 'Study',
      'ownerUid': 'u1',
      'callRemindersEnabled': true,
      'callSchedule': {
        '1': {'time': '19:00', 'callerUid': 'u2'},
      },
    });

    await service.updateCallSchedule(
      groupId: 'g1',
      schedule: GroupCallSchedule.empty,
    );

    final root = await firestore.collection('groups').doc('g1').get();
    expect(root.data()?['callRemindersEnabled'], isFalse);
    expect(root.data()?.containsKey('callSchedule'), isFalse);
    final doc = await firestore
        .collection('groups')
        .doc('g1')
        .collection('private')
        .doc('callSchedule')
        .get();
    expect(GroupCallSchedule.fromMap(doc.data()).isEmpty, isTrue);
  });

  test(
      'fetchCallSchedule migrates a legacy root roster into private/callSchedule',
      () async {
    await firestore.collection('groups').doc('g1').set({
      'name': 'Study',
      'ownerUid': 'u1',
      'callSchedule': {
        '2': {'time': '19:00', 'callerUid': 'u2'},
      },
    });

    final loaded = await service.fetchCallSchedule('g1');

    expect(loaded, equals(schedule));
    final root = await firestore.collection('groups').doc('g1').get();
    expect(root.data()?.containsKey('callSchedule'), isFalse);
    final doc = await firestore
        .collection('groups')
        .doc('g1')
        .collection('private')
        .doc('callSchedule')
        .get();
    expect(doc.exists, isTrue);
    expect(GroupCallSchedule.fromMap(doc.data()), equals(schedule));
  });

  test('fetchCallSchedule reads the private roster without touching the root',
      () async {
    await firestore.collection('groups').doc('g1').set({
      'name': 'Study',
      'ownerUid': 'u1',
    });
    await firestore
        .collection('groups')
        .doc('g1')
        .collection('private')
        .doc('callSchedule')
        .set(schedule.toMap());

    expect(await service.fetchCallSchedule('g1'), equals(schedule));
  });

  test('callSchedule stream emits the private roster', () async {
    await firestore
        .collection('groups')
        .doc('g1')
        .collection('private')
        .doc('callSchedule')
        .set(schedule.toMap());

    final first = await service.callSchedule('g1').first;
    expect(first, equals(schedule));
  });
}
