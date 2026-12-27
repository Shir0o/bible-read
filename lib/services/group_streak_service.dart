import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/group.dart';
import 'error_logger.dart';
import 'read_log_service.dart';

/// Longest history the Group Streak stream looks back.
const int groupStreakLookbackDays = 365;

/// Consecutive reading days the Group has read together up to [today].
///
/// A reading day counts when at least one member has Shown up (its date key is
/// in [shownUpDateKeys]). Weekdays not in [readingWeekdays] are rest days: they
/// neither extend nor break the streak, and days before [startDate] are
/// treated the same way. Today without an entry yet is not a miss.
int computeGroupStreak({
  required Set<String> shownUpDateKeys,
  required DateTime today,
  required List<int> readingWeekdays,
  DateTime? startDate,
}) {
  final weekdays = readingWeekdays.toSet();
  if (weekdays.isEmpty) return 0;

  final normalizedToday = _dateOnly(today);
  final normalizedStart = startDate == null ? null : _dateOnly(startDate);
  var day = normalizedToday;
  var streak = 0;

  for (var checked = 0; checked < groupStreakLookbackDays; checked++) {
    if (normalizedStart != null && day.isBefore(normalizedStart)) break;
    if (weekdays.contains(day.weekday)) {
      if (shownUpDateKeys.contains(ReadLogService.dateKeyFor(day))) {
        streak += 1;
      } else if (day.isBefore(normalizedToday)) {
        break;
      }
    }
    day = _shiftDate(day, -1);
  }

  return streak;
}

/// Live Group Streak count for a Group, derived from its members' read-log
/// entries. The reader is shown only the aggregate number — never who did or
/// did not show up.
class GroupStreakService {
  GroupStreakService({FirebaseFirestore? firestore})
      : firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore firestore;

  /// Emits the Group Streak for [group] as of [today], recomputed whenever
  /// the Group's read-log entries change. Emits an error on read failure so
  /// the UI can hide the banner rather than show a false zero.
  Stream<int> watchStreak(Group group, {required DateTime today}) {
    final normalizedToday = _dateOnly(today);
    final startDay = _shiftDate(normalizedToday, -groupStreakLookbackDays);
    final startKey = ReadLogService.dateKeyFor(startDay);
    final endKey = ReadLogService.dateKeyFor(normalizedToday);

    final query = firestore
        .collectionGroup('entries')
        .where('groupId', isEqualTo: group.id)
        .where('dateId', isGreaterThanOrEqualTo: startKey)
        .where('dateId', isLessThanOrEqualTo: endKey);

    int streakFrom(QuerySnapshot<Map<String, dynamic>> snapshot) {
      final shownUp = <String>{};
      final readLogPrefix = 'groups/${group.id}/read_log/';
      for (final doc in snapshot.docs) {
        // Only read_log entries count; progress entries live under
        // `groups/{id}/progress/...` and are a different signal.
        if (!doc.reference.path.startsWith(readLogPrefix)) continue;
        final dateId = (doc.data()['dateId'] as String?) ??
            doc.reference.parent.parent?.id;
        if (dateId != null && dateId.isNotEmpty) shownUp.add(dateId);
      }

      final plan = group.planConfig;
      return computeGroupStreak(
        shownUpDateKeys: shownUp,
        today: normalizedToday,
        readingWeekdays: plan?.weekdays ?? const [1, 2, 3, 4, 5, 6, 7],
        startDate: plan?.startDate,
      );
    }

    return query.snapshots().transform(
          StreamTransformer<QuerySnapshot<Map<String, dynamic>>,
              int>.fromHandlers(
            handleData: (snapshot, sink) => sink.add(streakFrom(snapshot)),
            handleError: (error, stackTrace, sink) {
              unawaited(ErrorLogger.log(error, stackTrace));
              sink.addError(error, stackTrace);
            },
          ),
        );
  }
}

DateTime _dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

DateTime _shiftDate(DateTime value, int days) =>
    DateTime(value.year, value.month, value.day + days);
