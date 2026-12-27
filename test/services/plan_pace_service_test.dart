// Persistence fixtures for "Adjust pace" (#810): what actually lands in
// Firestore.
//
//   - a personal schedule adjustment rewrites the plan in place, so the
//     document id and the reader's plan_progress survive;
//   - begin-again resets day one to today and drops completed day numbers,
//     but the Showing-up record (users/{uid}/reading) is never touched;
//   - a Group's Reschedule is the Cloud Function's to write, so that members'
//     marks move with it; the app only asks, and changes nothing on failure.
import 'package:bible_read/models/group_schedule.dart';
import 'package:bible_read/models/reading_plan.dart';
import 'package:bible_read/models/reading_plan_progress.dart';
import 'package:bible_read/services/plan_pace.dart';
import 'package:bible_read/services/plan_pace_service.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_remap_group_service.dart';

ReadingPlan _plan({DateTime? start}) {
  return ReadingPlan(
    id: 'p1',
    title: 'Morning Light',
    description: '',
    durationDays: 3,
    tags: const [],
    schedule: const [
      ReadingPlanDay(day: 1, readings: ['Gen 1']),
      ReadingPlanDay(day: 2, readings: ['Gen 2']),
      ReadingPlanDay(day: 3, readings: ['Gen 3']),
    ],
    config: start == null ? null : {'startDate': start.toIso8601String()},
  );
}

void main() {
  late FakeFirebaseFirestore firestore;
  late PlanPaceService paceService;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    paceService = PlanPaceService(firestore: firestore);
  });

  group('applyPersonalSchedule', () {
    test('rewrites the plan in place, keeping its document id', () async {
      final plan = _plan();
      await firestore.collection('custom_plans').doc('p1').set({
        ...plan.toJson(),
        'userId': 'u1',
      });

      final start = DateTime(2026, 1, 1);
      final days = PlanPace.datedPersonalSchedule(plan, start);
      await paceService.applyPersonalSchedule(
        uid: 'u1',
        plan: plan,
        startDate: start,
        adjusted: PlanPace.stretch(
          days: days,
          completedDateIds: {'2026-01-01'},
          resumeDate: DateTime(2026, 1, 4),
        ),
      );

      // Same document — no duplicate plan was created.
      final plans = await firestore.collection('custom_plans').get();
      expect(plans.docs, hasLength(1));
      expect(plans.docs.single.id, 'p1');

      final updated = ReadingPlan.fromJson({
        ...plans.docs.single.data(),
        'id': plans.docs.single.id,
      });
      // Finish moved out by 2 (Jan 3 → Jan 5); the schedule was renumbered.
      expect(updated.schedule.last.day, 5);
      expect(updated.durationDays, 5);
      // userId is preserved via the merge, so the plan is still findable.
      expect(plans.docs.single.data()['userId'], 'u1');
    });
  });

  group('beginPersonalPlanAgain', () {
    test('resets day one to today and preserves the Showing-up record',
        () async {
      final plan = _plan();
      final start = DateTime(2026, 1, 1);
      await firestore.collection('custom_plans').doc('p1').set({
        ...plan.toJson(),
        'userId': 'u1',
      });

      // The reader read day 1 on Jan 1 and that day counted as showing up:
      // the habit record lives at users/{uid}/reading/{date}.
      await firestore
          .collection('users')
          .doc('u1')
          .collection('plan_progress')
          .doc('p1')
          .set(
            UserPlanProgress(
              planId: 'p1',
              userId: 'u1',
              startDate: start,
              completedDays: [1],
            ).toFirestore(),
          );
      await firestore
          .collection('users')
          .doc('u1')
          .collection('reading')
          .doc('2026-01-01')
          .set({'read': true});

      final today = DateTime(2026, 3, 15);
      await paceService.beginPersonalPlanAgain(
        uid: 'u1',
        plan: plan,
        startDate: today,
        progress: UserPlanProgress(
          planId: 'p1',
          userId: 'u1',
          startDate: start,
          completedDays: [1],
        ),
      );

      // Day one is today again: progress re-anchored, completed days gone.
      final progress = UserPlanProgress.fromFirestore(
        await firestore
            .collection('users')
            .doc('u1')
            .collection('plan_progress')
            .doc('p1')
            .get(),
      );
      expect(progress.startDate, today);
      expect(progress.completedDays, isEmpty);

      final plans = await firestore.collection('custom_plans').get();
      final updated = ReadingPlan.fromJson({
        ...plans.docs.single.data(),
        'id': plans.docs.single.id,
      });
      expect(updated.schedule.first.day, 1);

      // The Showing-up record survives — begin again never touches it.
      final habit = await firestore
          .collection('users')
          .doc('u1')
          .collection('reading')
          .doc('2026-01-01')
          .get();
      expect(habit.exists, isTrue);
      expect(habit.data()?['read'], isTrue);
    });

    test('creates progress when none exists', () async {
      final plan = _plan();
      await firestore.collection('custom_plans').doc('p1').set({
        ...plan.toJson(),
        'userId': 'u1',
      });

      final today = DateTime(2026, 3, 15);
      await paceService.beginPersonalPlanAgain(
        uid: 'u1',
        plan: plan,
        startDate: today,
        progress: UserPlanProgress(
          planId: 'p1',
          userId: 'u1',
          startDate: DateTime(2026, 1, 1),
          completedDays: const [],
        ),
      );

      final progress = await firestore
          .collection('users')
          .doc('u1')
          .collection('plan_progress')
          .doc('p1')
          .get();
      expect(progress.exists, isTrue);
      expect(progress.data()?['completedDays'], isEmpty);
    });
  });

  group('rescheduleGroup', () {
    final current = [
      GroupSchedule(date: DateTime(2026, 1, 1), chapters: const ['Genesis 1']),
      GroupSchedule(date: DateTime(2026, 1, 2), chapters: const ['Genesis 2']),
    ];
    final adjusted = [
      GroupSchedule(date: DateTime(2026, 1, 5), chapters: const ['Genesis 1']),
      GroupSchedule(date: DateTime(2026, 1, 6), chapters: const ['Genesis 2']),
    ];
    late FakeRemapGroupService groupService;

    Future<void> seedGroup({Map<String, dynamic>? planConfig}) async {
      final group = firestore.collection('groups').doc('g1');
      await group.set({
        'ownerUid': 'u1',
        'name': 'Morning Crew',
        if (planConfig != null) 'planConfig': planConfig,
      });
      for (final day in current) {
        await group
            .collection('schedule')
            .doc(PlanPace.dateId(day.date))
            .set(day.toFirestore());
      }
    }

    Future<void> reschedule({String uid = 'u1', List<GroupSchedule>? from}) =>
        paceService.rescheduleGroup(
          uid: uid,
          groupId: 'g1',
          current: from ?? current,
          adjusted: adjusted,
          groupService: groupService,
        );

    Future<Set<String>> scheduleIds() async => (await firestore
            .collection('groups')
            .doc('g1')
            .collection('schedule')
            .get())
        .docs
        .map((doc) => doc.id)
        .toSet();

    setUp(() => groupService = FakeRemapGroupService(firestore: firestore));

    test('refuses a non-owner without asking the function', () async {
      await seedGroup();

      await expectLater(reschedule(uid: 'u2'), throwsStateError);

      expect(groupService.revisions, isEmpty);
      expect(await scheduleIds(), {'2026-01-01', '2026-01-02'});
    });

    test('names the stored revision and leaves the schedule to the function',
        () async {
      await seedGroup(planConfig: {'revision': 3});
      groupService.onCall = () async {
        // Members' ticks are positions in the old schedule, so the function
        // must still find it.
        expect(await scheduleIds(), {'2026-01-01', '2026-01-02'});
      };

      await reschedule();

      expect(groupService.revisions, [3]);
      expect(await scheduleIds(), {'2026-01-05', '2026-01-06'});
    });

    test('changes nothing when the function fails', () async {
      await seedGroup(planConfig: {'revision': 3});
      groupService.onCall = () async => throw Exception('unavailable');

      await expectLater(reschedule(), throwsException);

      expect(await scheduleIds(), {'2026-01-01', '2026-01-02'});
      final group = await firestore.collection('groups').doc('g1').get();
      expect(group.data()!['planConfig'], {'revision': 3});
    });

    test('succeeds when only the answer was lost', () async {
      await seedGroup(planConfig: {'revision': 3});
      groupService.loseAnswer = true;

      await reschedule();

      expect(groupService.revisions, [3]);
      expect(await scheduleIds(), {'2026-01-05', '2026-01-06'});
    });

    test('refuses when the stored schedule is not the one adjusted', () async {
      await seedGroup(planConfig: {'revision': 3});

      await expectLater(reschedule(from: [current.first]), throwsStateError);

      expect(groupService.revisions, isEmpty);
    });

    test('records the plan settings of a Group that never had any', () async {
      await seedGroup();

      await reschedule();

      expect(groupService.revisions, [0]);
      final group = await firestore.collection('groups').doc('g1').get();
      final config = group.data()!['planConfig'] as Map;
      expect(config['books'], ['Genesis']);
      expect(config['revision'], 1);
    });
  });
}
