import 'package:cloud_firestore/cloud_firestore.dart';

import '../theme/breakpoints.dart';
import 'error_logger.dart';

/// Records daily app-open events for the aggregate usage baseline.
///
/// One document per reader per local day lives at
/// `users/{uid}/app_opens/{YYYY-MM-DD}`, marked `web` when any of the day's
/// opens was on the website. Readers who turned off usage
/// measurement in Settings are skipped, including when the preference cannot
/// be read. Writes are best-effort and never block or throw into the UI.
class UsageEventService {
  UsageEventService({FirebaseFirestore? firestore})
      : firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore firestore;

  static String dateKey(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Records that [uid] opened the app on [date], once per day.
  Future<void> recordAppOpen({
    required String uid,
    required DateTime date,
  }) async {
    try {
      final settings = await firestore
          .collection('users')
          .doc(uid)
          .collection('settings')
          .doc('general')
          .get();
      if (settings.data()?['usageMeasurementEnabled'] == false) return;

      final key = dateKey(date);
      await firestore
          .collection('users')
          .doc(uid)
          .collection('app_opens')
          .doc(key)
          .set({
        'opened': true,
        'date': key,
        if (Breakpoints.web) 'web': true,
        'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e, st) {
      await _safeLog(e, st);
    }
  }

  static Future<void> _safeLog(Object e, StackTrace? st) async {
    try {
      await ErrorLogger.log(e, st);
    } catch (_) {}
  }
}
