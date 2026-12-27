import 'package:cloud_functions/cloud_functions.dart';

import 'app_check_service.dart';
import 'error_logger.dart';

/// Result of a caller marking attendees' Reading for a Group's call day.
class CallCheckinResult {
  /// Members whose Reading was marked by this call.
  final List<String> marked;

  /// Members who had already marked that day and were skipped.
  final List<String> alreadyMarked;

  /// Requested uids that could not be marked (for example, no longer members
  /// or no longer agreed to caller check-in).
  final List<String> skipped;

  const CallCheckinResult({
    required this.marked,
    required this.alreadyMarked,
    required this.skipped,
  });

  static const CallCheckinResult empty = CallCheckinResult(
    marked: [],
    alreadyMarked: [],
    skipped: [],
  );

  /// Reads the callable response, tolerating missing or malformed lists.
  factory CallCheckinResult.fromResponse(dynamic raw) {
    List<String> read(String key) {
      if (raw is! Map) return const [];
      final value = raw[key];
      if (value is! List) return const [];
      return value.whereType<String>().toList();
    }

    return CallCheckinResult(
      marked: read('marked'),
      alreadyMarked: read('alreadyMarked'),
      skipped: read('skipped'),
    );
  }
}

/// Invokes the `markCallAttendees` Cloud Function.
typedef CallCheckinInvoker = Future<dynamic> Function(
  Map<String, dynamic> data,
);

/// Marks the day's Reading for the members a Group's caller says were on the
/// call. The Cloud Function enforces that the caller is today's assigned caller
/// and that each member agreed to caller check-in.
class CallCheckinService {
  final CallCheckinInvoker _invoker;

  CallCheckinService({
    FirebaseFunctions? functions,
    CallCheckinInvoker? invoker,
  }) : _invoker = invoker ??
            ((data) async {
              final f = functions ??
                  FirebaseFunctions.instanceFor(region: 'us-central1');
              final response = await AppCheckService.instance.guard(
                () => f.httpsCallable('markCallAttendees').call(data),
              );
              return response.data;
            });

  /// `YYYY-MM-DD` for [date] in the device's local calendar.
  static String dateKeyFor(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  /// Marks [date]'s Reading for [uids] in [groupId]. Duplicate uids collapse.
  Future<CallCheckinResult> markAttendees({
    required String groupId,
    required DateTime date,
    required Iterable<String> uids,
  }) async {
    final uniqueUids = uids.toSet().toList();
    if (uniqueUids.isEmpty) return CallCheckinResult.empty;
    try {
      final raw = await _invoker({
        'groupId': groupId,
        'date': dateKeyFor(date),
        'uids': uniqueUids,
      });
      return CallCheckinResult.fromResponse(raw);
    } catch (e, st) {
      ErrorLogger.log(e, st);
      rethrow;
    }
  }
}
