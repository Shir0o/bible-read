import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/reading_rhythm.dart';
import 'error_logger.dart';
import 'read_log_service.dart';

/// Loads what [ReadingRhythm] needs: the days a reader has shown up and the
/// time they marked each one.
class ReadingRhythmService {
  ReadingRhythmService({FirebaseFirestore? firestore})
      : firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore firestore;

  Future<ReadingRhythm> load(String uid, {required DateTime today}) async {
    final days = <DateTime, DateTime?>{};
    final reading = await firestore
        .collection('users')
        .doc(uid)
        .collection('reading')
        .get();
    for (final doc in reading.docs) {
      final data = doc.data();
      final date = DateTime.tryParse(doc.id);
      if (date == null || data['read'] != true) continue;
      days[date] = _timeOn(date, data['readAt']);
    }

    // Days marked before `readAt` was saved have their time only in the Group
    // feeds, and a few days are recorded nowhere else.
    try {
      final start = DateTime(
        today.year,
        today.month,
        today.day - ReadingRhythm.windowDays,
      );
      final entries = await firestore
          .collectionGroup('entries')
          .where('uid', isEqualTo: uid)
          .where(
            'dateId',
            isGreaterThanOrEqualTo: ReadLogService.dateKeyFor(start),
          )
          .get();
      final fromFeeds = <DateTime, DateTime?>{};
      for (final doc in entries.docs) {
        final data = doc.data();
        final date = DateTime.tryParse(data['dateId'] as String? ?? '');
        if (date == null || data['read'] == false) continue;
        final time = _timeOn(date, data['timestamp']);
        final known = fromFeeds[date];
        fromFeeds[date] =
            known == null || (time != null && time.isBefore(known))
                ? time
                : known;
      }
      fromFeeds.forEach((date, time) => days[date] ??= time);
    } catch (e, st) {
      // The reader's own record is enough for everything but older times.
      ErrorLogger.log(e, st);
    }

    return ReadingRhythm.from(days, today: today);
  }

  /// The local time of [stamp], if it falls on [date]. A time from another day
  /// says nothing about when that day's reading happened.
  static DateTime? _timeOn(DateTime date, Object? stamp) {
    if (stamp is! Timestamp) return null;
    final time = stamp.toDate();
    return time.year == date.year &&
            time.month == date.month &&
            time.day == date.day
        ? time
        : null;
  }
}
