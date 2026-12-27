import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/group_plan_config.dart';
import '../models/group_schedule.dart';
import '../models/reading_plan.dart';
import '../models/reading_plan_progress.dart';
import 'group_service.dart';
import 'plan_pace.dart';

/// Persists the outcome of "Adjust pace" (#810).
///
/// A personal plan's schedule lives on the `custom_plans` document, so the
/// two options that re-shape it rewrite the plan in place — the same contract
/// as the edit flow: the document id is preserved so the reader's
/// `plan_progress` (and through it their completed days) survives.
///
/// A Shared plan's schedule belongs to the Group: one member must not move
/// the finish line for everyone else. So the adjusting reader's pace lives in
/// a private overlay at `users/{uid}/plan_pace/{groupId}`, which each of that
/// reader's views applies on top of the Group's schedule. The write path here
/// reaches nothing but the reader's own documents — the Group's schedule and
/// the other members' progress are untouched by construction.
class PlanPaceService {
  final FirebaseFirestore firestore;

  PlanPaceService({required this.firestore});

  /// Writes a personal plan's re-dated [adjusted] schedule onto its document.
  /// Completed days keep their dates under stretch and redistribution, so
  /// their day numbers — and the reader's `completedDays` — stay valid.
  Future<void> applyPersonalSchedule({
    required String uid,
    required ReadingPlan plan,
    required DateTime startDate,
    required List<GroupSchedule> adjusted,
  }) async {
    final updated = PlanPace.withAdjustedSchedule(plan, startDate, adjusted);
    await firestore.collection('custom_plans').doc(plan.id).set(
      {
        ...updated.toJson(),
        'userId': uid,
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  /// Begin again for a personal plan: re-anchors the schedule so day one is
  /// [startDate] and drops the reader's completed day numbers, so day one is
  /// owed again. The Showing-up record — the per-user `reading` collection
  /// and the per-Group feed entries — lives outside `plan_progress` and is
  /// never touched here (#810; #790 story 9).
  Future<void> beginPersonalPlanAgain({
    required String uid,
    required ReadingPlan plan,
    required DateTime startDate,
    required UserPlanProgress progress,
  }) async {
    final adjusted = PlanPace.beginAgain(
      days: PlanPace.datedPersonalSchedule(plan, progress.startDate),
      startDate: startDate,
    );
    await applyPersonalSchedule(
      uid: uid,
      plan: plan,
      startDate: startDate,
      adjusted: adjusted,
    );

    final progressRef = firestore
        .collection('users')
        .doc(uid)
        .collection('plan_progress')
        .doc(plan.id);
    await progressRef.set({
      'planId': plan.id,
      'userId': uid,
      'startDate': Timestamp.fromDate(startDate),
      'completedDays': <int>[],
      if (progress.lastReadDate != null)
        'lastReadDate': Timestamp.fromDate(progress.lastReadDate!),
      'isArchived': progress.isArchived,
    });
  }

  /// Owner-only Reschedule: replaces the Group schedule [current] with
  /// [adjusted] for every member.
  ///
  /// The `remapGroupProgress` Cloud Function does all of it, because marks are
  /// positions in the schedule and only the server may move other members'
  /// marks. When it cannot be reached or refuses, this throws and nothing has
  /// changed: writing the schedule from here would strand everyone's marks.
  Future<void> rescheduleGroup({
    required String uid,
    required String groupId,
    required List<GroupSchedule> current,
    required List<GroupSchedule> adjusted,
    required GroupService groupService,
  }) async {
    final groupRef = firestore.collection('groups').doc(groupId);
    // From the server: a cached revision or schedule may be out of date.
    const server = GetOptions(source: Source.server);
    final group = (await groupRef.get(server)).data();
    if (group == null) throw StateError('Group not found: $groupId');
    if (group['ownerUid'] != uid) {
      throw StateError('Only the group owner can reschedule this group.');
    }
    final revision = _revisionOf(group);

    Future<List<GroupSchedule>> storedSchedule() async =>
        (await groupRef.collection('schedule').get(server))
            .docs
            .map(GroupSchedule.fromFirestore)
            .toList();
    if (!_sameSchedule(await storedSchedule(), current)) {
      throw StateError('The schedule changed since it was loaded.');
    }

    // The function only bumps the revision. On its own that would read as a
    // plan with default settings, so record the ones the schedule implies.
    if (group['planConfig'] is! Map) {
      await groupService.updatePlanConfig(
        groupId: groupId,
        config: GroupPlanDraft.inferFromSchedule(current),
      );
    }

    try {
      await groupService.remapGroupProgressCallable(
        groupId: groupId,
        expectedRevision: revision,
        newDays: adjusted,
      );
    } catch (_) {
      // The work can finish and only the answer be lost.
      final after = (await groupRef.get(server)).data();
      final applied = after != null &&
          _revisionOf(after) == revision + 1 &&
          _sameSchedule(await storedSchedule(), adjusted);
      if (!applied) rethrow;
    }
  }

  static int _revisionOf(Map<String, dynamic> group) {
    final config = group['planConfig'];
    return config is Map ? (config['revision'] as num?)?.toInt() ?? 0 : 0;
  }

  static bool _sameSchedule(List<GroupSchedule> a, List<GroupSchedule> b) {
    Map<String, String> chapters(List<GroupSchedule> days) => {
          for (final day in days)
            PlanPace.dateId(day.date): day.chapters.join('\n'),
        };
    return mapEquals(chapters(a), chapters(b));
  }
}
