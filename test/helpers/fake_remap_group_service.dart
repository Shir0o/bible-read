import 'package:bible_read/models/group_schedule.dart';
import 'package:bible_read/services/group_service.dart';

/// Stands in for the `remapGroupProgress` Cloud Function, which writes the new
/// schedule and bumps the revision.
class FakeRemapGroupService extends GroupService {
  FakeRemapGroupService({required super.firestore});

  /// The revision each call named.
  final revisions = <int>[];

  /// Runs before anything is written; throw from it to fail the call.
  Future<void> Function()? onCall;

  /// Finishes the work, then fails as if the answer never arrived.
  bool loseAnswer = false;

  @override
  Future<void> remapGroupProgressCallable({
    required String groupId,
    required int expectedRevision,
    required List<GroupSchedule> newDays,
  }) async {
    revisions.add(expectedRevision);
    await onCall?.call();
    final group = firestore.collection('groups').doc(groupId);
    final schedule = group.collection('schedule');
    for (final doc in (await schedule.get()).docs) {
      await doc.reference.delete();
    }
    for (final day in newDays) {
      await schedule.doc(GroupService.dateId(day.date)).set(day.toFirestore());
    }
    await group.update({'planConfig.revision': expectedRevision + 1});
    if (loseAnswer) throw Exception('deadline-exceeded');
  }
}
