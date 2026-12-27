import 'package:cloud_firestore/cloud_firestore.dart';

import 'error_logger.dart';

/// Records the experiment signals for the caller reminder: when a caller opens
/// the app on their day and when they share the ready-made text. Writes are
/// best-effort and never block the UI.
class CallerActivityService {
  final FirebaseFirestore firestore;

  CallerActivityService({FirebaseFirestore? firestore})
      : firestore = firestore ?? FirebaseFirestore.instance;

  static String dateKey(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  CollectionReference<Map<String, dynamic>> _events(String groupId) =>
      firestore.collection('groups').doc(groupId).collection('callerActivity');

  /// One open per caller per group per day (the document id makes it
  /// idempotent across launches and rebuilds).
  Future<void> recordOpen({
    required String groupId,
    required String uid,
    required DateTime date,
  }) async {
    final key = dateKey(date);
    try {
      await _events(groupId).doc('${key}_${uid}_open').set({
        'uid': uid,
        'type': 'open',
        'date': key,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e, st) {
      await _safeLog(e, st);
    }
  }

  /// One document per share action, so repeated shares are countable.
  Future<void> recordShare({
    required String groupId,
    required String uid,
    required DateTime date,
  }) =>
      _recordAction(groupId: groupId, uid: uid, date: date, type: 'share');

  /// One document per copy-to-clipboard action, kept distinct from Share so
  /// the experiment can tell the two sharing paths apart.
  Future<void> recordCopy({
    required String groupId,
    required String uid,
    required DateTime date,
  }) =>
      _recordAction(groupId: groupId, uid: uid, date: date, type: 'copy');

  Future<void> _recordAction({
    required String groupId,
    required String uid,
    required DateTime date,
    required String type,
  }) async {
    final key = dateKey(date);
    try {
      await _events(groupId).add({
        'uid': uid,
        'type': type,
        'date': key,
        'createdAt': FieldValue.serverTimestamp(),
      });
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
