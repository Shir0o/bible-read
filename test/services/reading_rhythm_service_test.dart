import 'package:bible_read/services/reading_rhythm_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  final today = DateTime(2026, 12, 31);

  setUp(() => firestore = FakeFirebaseFirestore());

  Future<void> reading(String day, Map<String, Object> data) => firestore
      .collection('users')
      .doc('u1')
      .collection('reading')
      .doc(day)
      .set(data);

  Future<void> entry(
    String day,
    DateTime time, {
    String uid = 'u1',
    String group = 'g1',
  }) =>
      firestore
          .collection('groups')
          .doc(group)
          .collection('read_log')
          .doc(day)
          .collection('entries')
          .doc(uid)
          .set({
        'uid': uid,
        'dateId': day,
        'timestamp': Timestamp.fromDate(time),
      });

  Future<List<int>> minutes() async =>
      (await ReadingRhythmService(firestore: firestore).load(
        'u1',
        today: today,
      ))
          .minutes;

  test('own time comes first, then the earliest Group entry', () async {
    await reading('2026-12-29', {
      'read': true,
      'readAt': Timestamp.fromDate(DateTime(2026, 12, 29, 6)),
    });
    await entry('2026-12-29', DateTime(2026, 12, 29, 9));
    await reading('2026-12-30', {'read': true});
    await entry('2026-12-30', DateTime(2026, 12, 30, 8));
    await entry('2026-12-30', DateTime(2026, 12, 30, 7), group: 'g2');
    await entry('2026-12-31', DateTime(2026, 12, 31, 5), uid: 'u2');

    expect(await minutes(), [6 * 60, 7 * 60]);
  });

  test('a day marked on another day counts without a time', () async {
    await reading('2026-12-30', {
      'read': true,
      'readAt': Timestamp.fromDate(DateTime(2026, 12, 31, 8)),
    });

    final rhythm = await ReadingRhythmService(firestore: firestore)
        .load('u1', today: today);
    expect(rhythm.daysShownUp, 1);
    expect(rhythm.minutes, isEmpty);
  });

  test('a cleared day does not count', () async {
    await reading('2026-12-30', {
      'read': false,
      'readAt': Timestamp.fromDate(DateTime(2026, 12, 30, 8)),
    });

    final rhythm = await ReadingRhythmService(firestore: firestore)
        .load('u1', today: today);
    expect(rhythm.daysShownUp, 0);
  });
}
