import 'package:bible_read/models/group.dart';
import 'package:bible_read/models/group_plan_config.dart';
import 'package:bible_read/services/group_streak_service.dart';
import 'package:bible_read/services/read_log_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('computeGroupStreak', () {
    // 2026-03-04 is a Wednesday.
    final today = DateTime(2026, 3, 4);
    const everyDay = [1, 2, 3, 4, 5, 6, 7];

    String key(int day) => ReadLogService.dateKeyFor(DateTime(2026, 3, day));

    test('counts consecutive reading days through today', () {
      expect(
        computeGroupStreak(
          shownUpDateKeys: {key(2), key(3), key(4)},
          today: today,
          readingWeekdays: everyDay,
        ),
        3,
      );
    });

    test('today without an entry yet does not break the streak', () {
      expect(
        computeGroupStreak(
          shownUpDateKeys: {key(2), key(3)},
          today: today,
          readingWeekdays: everyDay,
        ),
        2,
      );
    });

    test('a missed reading day breaks the streak', () {
      expect(
        computeGroupStreak(
          shownUpDateKeys: {key(1), key(3)},
          today: today,
          readingWeekdays: everyDay,
        ),
        1,
      );
    });

    test('rest days neither extend nor break the streak', () {
      // Sunday 2026-03-01 is a rest day when reading Monday-Saturday.
      expect(
        computeGroupStreak(
          shownUpDateKeys: {
            ReadLogService.dateKeyFor(DateTime(2026, 2, 28)),
            key(2),
            key(3),
          },
          today: today,
          readingWeekdays: const [1, 2, 3, 4, 5, 6],
        ),
        3,
      );
    });

    test('days before the plan start date are rest days', () {
      expect(
        computeGroupStreak(
          shownUpDateKeys: {key(1), key(2), key(3)},
          today: today,
          readingWeekdays: everyDay,
          startDate: DateTime(2026, 3, 3),
        ),
        1,
      );
    });

    test('no reading weekdays yields zero', () {
      expect(
        computeGroupStreak(
          shownUpDateKeys: {key(3), key(4)},
          today: today,
          readingWeekdays: const [],
        ),
        0,
      );
    });
  });

  group('GroupStreakService', () {
    late FakeFirebaseFirestore firestore;
    late GroupStreakService service;
    final today = DateTime(2026, 3, 4);
    const group = Group(id: 'g1', name: 'Study', ownerUid: 'u1');

    String key(int day) => ReadLogService.dateKeyFor(DateTime(2026, 3, day));

    Future<void> seedReadLog({
      required String groupId,
      required String uid,
      required int day,
    }) async {
      final dateKey = key(day);
      await firestore
          .collection('groups')
          .doc(groupId)
          .collection('read_log')
          .doc(dateKey)
          .collection('entries')
          .doc(uid)
          .set({
        'uid': uid,
        'groupId': groupId,
        'dateId': dateKey,
        'name': 'Reader',
        'timestamp': Timestamp.fromDate(DateTime(2026, 3, day, 8)),
      });
    }

    Future<void> seedProgress({
      required String groupId,
      required String uid,
      required int day,
    }) async {
      final dateKey = key(day);
      await firestore
          .collection('groups')
          .doc(groupId)
          .collection('progress')
          .doc(dateKey)
          .collection('entries')
          .doc(uid)
          .set({
        'uid': uid,
        'groupId': groupId,
        'dateId': dateKey,
        'done': true,
        'count': 1,
      });
    }

    setUp(() {
      firestore = FakeFirebaseFirestore();
      service = GroupStreakService(firestore: firestore);
    });

    test('counts read_log entries for the group and ignores progress',
        () async {
      await firestore.collection('groups').doc('g1').set({
        'name': 'Study',
        'ownerUid': 'u1',
      });
      await seedReadLog(groupId: 'g1', uid: 'u1', day: 3);
      await seedReadLog(groupId: 'g1', uid: 'u1', day: 4);
      await seedReadLog(groupId: 'g2', uid: 'u1', day: 4);
      await seedProgress(groupId: 'g1', uid: 'u2', day: 2);

      final streak = await service.watchStreak(group, today: today).first;

      expect(streak, 2);
    });

    test('uses the group reading weekdays for rest days', () async {
      await seedReadLog(groupId: 'g1', uid: 'u1', day: 3);
      await seedReadLog(groupId: 'g1', uid: 'u1', day: 4);
      final groupWithRestDay = Group(
        id: 'g1',
        name: 'Study',
        ownerUid: 'u1',
        planConfig: GroupPlanDraft.initial(startDate: DateTime(2026, 2, 1))
            .copyWith(weekdays: const [1, 2, 3, 4, 5, 6]),
      );

      final streak = await service
          .watchStreak(groupWithRestDay, today: DateTime(2026, 3, 5))
          .first;

      // 2026-03-05 is Thursday; Wednesday 4 and Tuesday 3 count, and Sunday
      // 2026-03-01 as a rest day is skipped.
      expect(streak, 2);
    });
  });
}
