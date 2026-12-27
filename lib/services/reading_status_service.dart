import 'dart:async';
import 'dart:collection';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'data_cache_service.dart';
import 'error_logger.dart';
import 'private_user_data_service.dart';

/// Result of fetching read status data.
class ReadingStatus {
  /// Whether the user has marked today as read.
  final bool readToday;

  /// Flags for each day of the current week (Sunday to Saturday).
  final List<bool> pastWeek;

  /// Flags for each day of the current month.
  final List<bool> pastMonth;

  /// Set of all dates currently loaded as read.
  final Set<DateTime> readDates;

  /// Current streak count.
  final int streak;

  /// Total number of days the user has read.
  final int totalReadDays;

  /// Remaining grace credits available for the current summary month.
  final int graceCreditsAvailable;

  /// Identifier of the month associated with [graceCreditsAvailable].
  final String graceCreditsMonth;

  /// Highest streak count recorded for the user, if available.
  final int longestStreak;

  /// Creates a [ReadingStatus].
  const ReadingStatus({
    required this.readToday,
    required this.pastWeek,
    required this.pastMonth,
    required this.readDates,
    required this.streak,
    required this.totalReadDays,
    required this.graceCreditsAvailable,
    required this.graceCreditsMonth,
    this.longestStreak = 0,
  });
}

/// Summary statistics returned after updating the summary document.
class SummaryStats {
  /// Consecutive days the user has read up to today.
  final int streak;

  /// Total number of days the user has read.
  final int totalReadDays;

  /// Number of grace credits remaining for the active month.
  final int graceCreditsAvailable;

  /// Number of grace credits consumed for the active month.
  final int graceCreditsUsed;

  /// Identifier of the month the grace credit counters apply to.
  final String graceCreditsMonth;

  /// Date that was just counted toward the streak when the summary ran.
  final DateTime? coveredDate;

  /// Whether [coveredDate] was satisfied by a grace credit instead of a read.
  final bool coveredViaGrace;

  /// Creates [SummaryStats].
  const SummaryStats({
    required this.streak,
    required this.totalReadDays,
    required this.graceCreditsAvailable,
    required this.graceCreditsUsed,
    required this.graceCreditsMonth,
    required this.coveredDate,
    required this.coveredViaGrace,
  });
}

/// Service responsible for reading status and summary calculations.
class ReadingStatusService {
  /// Firestore instance used for database operations.
  final FirebaseFirestore firestore;

  /// Authentication instance for the current user.
  final FirebaseAuth auth;

  /// Provides the current timestamp. Tests can override this to evaluate
  /// calculations against a fixed point in time.
  final DateTime Function() nowProvider;

  /// Optional cache for avoiding redundant Firestore reads.
  final DataCacheService? cache;

  /// Creates a [ReadingStatusService] using default Firebase instances.
  ReadingStatusService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    DateTime Function()? dateProvider,
    DateTime Function()? nowProvider,
    this.cache,
  })  : firestore = firestore ?? FirebaseFirestore.instance,
        auth = auth ?? FirebaseAuth.instance,
        nowProvider = nowProvider ?? dateProvider ?? DateTime.now;

  /// Cache key for the current user's reading status.
  String get _cacheKey {
    final uid = auth.currentUser?.uid ?? 'anon';
    return 'reading_status:$uid';
  }

  /// Clears cached reading status so the next [fetchStatus] call hits
  /// Firestore. Call this after the user marks a day as read or performs
  /// any other mutation.
  void invalidateCache() {
    cache?.invalidate(_cacheKey);
  }

  /// Fetches today's read flag and calendar history. Ensures the user
  /// document exists and backfills missing calendar entries.
  ///
  /// When a [cache] is provided, returns the cached result if it has not
  /// expired. Pass [forceRefresh] to bypass the cache.
  Future<ReadingStatus> fetchStatus({bool forceRefresh = false}) async {
    if (!forceRefresh && cache != null) {
      return cache!.getOrFetch<ReadingStatus>(
        _cacheKey,
        () => _fetchStatusFromFirestore(),
      );
    }
    return _fetchStatusFromFirestore();
  }

  /// Streams the current reading status. Emits once for the initial state,
  /// then again whenever a document that feeds the status changes.
  Stream<ReadingStatus> watchStatus() {
    final user = auth.currentUser;
    if (user == null) {
      return Stream<ReadingStatus>.value(_emptyStatus());
    }

    final controller = StreamController<ReadingStatus>();
    final subscriptions = <StreamSubscription<dynamic>>[];
    var fetching = false;
    var pending = false;
    var closed = false;

    final userDocRef = firestore.collection('users').doc(user.uid);

    Future<void> emitStatus() async {
      if (closed) return;
      if (fetching) {
        pending = true;
        return;
      }
      fetching = true;
      do {
        pending = false;
        try {
          final status = await _fetchStatusFromFirestore();
          if (closed == false) controller.add(status);
        } catch (e, st) {
          if (closed == false) controller.addError(e, st);
        }
      } while (pending);
      fetching = false;
    }

    void watch(Stream<dynamic> stream) {
      subscriptions.add(stream.listen(
        (_) => unawaited(emitStatus()),
        onError: (Object e, StackTrace st) => unawaited(emitStatus()),
      ));
    }

    watch(userDocRef.snapshots());
    watch(userDocRef.collection('reading').snapshots());
    watch(userDocRef.collection('summary').doc('data').snapshots());

    controller.onCancel = () async {
      closed = true;
      for (final subscription in subscriptions) {
        await subscription.cancel();
      }
    };

    return controller.stream;
  }

  /// Streams only the current streak value from the user summary document.
  Stream<int> watchStreak(String uid) {
    return firestore
        .collection('users')
        .doc(uid)
        .collection('summary')
        .doc('data')
        .snapshots()
        .map((doc) {
      final data = doc.data();
      final value = data?['streak'];
      if (value is num) return value.toInt();
      return 0;
    });
  }

  /// Streams the set of read dates in the [daysBack] window ending at
  /// [referenceDate], recomputed whenever the reading documents change.
  Stream<Set<DateTime>> watchReadDatesForRange(
    String uid,
    int daysBack, {
    DateTime? referenceDate,
  }) {
    final base = referenceDate != null
        ? _dateOnly(referenceDate)
        : _dateOnly(nowProvider());
    final startDate = _shiftDate(base, -(daysBack - 1));

    return firestore
        .collection('users')
        .doc(uid)
        .collection('reading')
        .where(FieldPath.documentId,
            isGreaterThanOrEqualTo: _formatDateKey(startDate))
        .where(FieldPath.documentId, isLessThanOrEqualTo: _formatDateKey(base))
        .snapshots()
        .map((snapshot) {
      final dates = <DateTime>{};
      for (final doc in snapshot.docs) {
        if (doc.data()['read'] == true) {
          final parsed = DateTime.tryParse(doc.id);
          if (parsed != null) {
            dates.add(DateTime(parsed.year, parsed.month, parsed.day));
          }
        }
      }
      return dates;
    });
  }

  /// Computes reading status deterministically from a set of [readDates]
  /// and the reference date [today].
  ///
  /// This derivation is offline-safe and independent of remote summary documents.
  static ReadingStatus deriveStatusFromDates({
    required Set<DateTime> readDates,
    required DateTime today,
    int? longestStreak,
  }) {
    final normalizedToday = _dateOnly(today);
    final normalizedDates = <DateTime>{};
    for (final d in readDates) {
      normalizedDates.add(_dateOnly(d));
    }

    final readToday = normalizedDates.contains(normalizedToday);

    // Compute this week's Sunday (calendar week: Sunday to Saturday)
    final currentWeekday = normalizedToday.weekday; // 1 = Mon, ..., 7 = Sun
    final sunday = _shiftDate(normalizedToday, -(currentWeekday % 7));
    final pastWeek = List<bool>.generate(7, (i) {
      final date = _shiftDate(sunday, i);
      return normalizedDates.contains(date);
    });

    final daysInMonth =
        DateTime(normalizedToday.year, normalizedToday.month + 1, 0).day;
    final pastMonth = List<bool>.generate(daysInMonth, (i) {
      final date = DateTime(normalizedToday.year, normalizedToday.month, i + 1);
      return normalizedDates.contains(date);
    });

    final totalReadDays = normalizedDates.length;
    final currentMonthKey =
        '${normalizedToday.year}-${normalizedToday.month.toString().padLeft(2, '0')}';

    if (normalizedDates.isEmpty) {
      return ReadingStatus(
        readToday: false,
        pastWeek: pastWeek,
        pastMonth: pastMonth,
        readDates: normalizedDates,
        streak: 0,
        totalReadDays: 0,
        graceCreditsAvailable: 0,
        graceCreditsMonth: currentMonthKey,
        longestStreak: longestStreak ?? 0,
      );
    }

    final sortedDates = normalizedDates.toList()..sort();
    final readDateSet = normalizedDates.map(_formatDateKey).toSet();

    final computation = _computeStreakAndCredits(
      today: normalizedToday,
      sortedDates: sortedDates,
      readDateSet: readDateSet,
      formatDate: _formatDateKey,
      formatMonth: (d) => '${d.year}-${d.month.toString().padLeft(2, '0')}',
    );

    final currentMonthCredits = computation.monthLedgers[currentMonthKey] ??
        _MonthlyCreditLedger(
          monthKey: currentMonthKey,
          monthStart: DateTime(normalizedToday.year, normalizedToday.month, 1),
        );
    final graceCreditsAvailable =
        currentMonthCredits.available(normalizedToday);

    int maxStreak = longestStreak ?? 0;
    if (sortedDates.isNotEmpty) {
      int current = 1;
      int historicalLongest = 1;
      for (int i = 1; i < sortedDates.length; i++) {
        final diff = sortedDates[i].difference(sortedDates[i - 1]).inDays;
        if (diff == 1) {
          current += 1;
        } else if (diff > 1) {
          current = 1;
        }
        if (current > historicalLongest) {
          historicalLongest = current;
        }
      }
      if (historicalLongest > maxStreak) {
        maxStreak = historicalLongest;
      }
    }
    if (computation.streak > maxStreak) {
      maxStreak = computation.streak;
    }

    return ReadingStatus(
      readToday: readToday,
      pastWeek: pastWeek,
      pastMonth: pastMonth,
      readDates: normalizedDates,
      streak: computation.streak,
      totalReadDays: totalReadDays,
      graceCreditsAvailable: graceCreditsAvailable,
      graceCreditsMonth: currentMonthKey,
      longestStreak: maxStreak,
    );
  }

  ReadingStatus _emptyStatus() {
    final today = _dateOnly(nowProvider());
    final defaultMonthKey =
        '${today.year}-${today.month.toString().padLeft(2, '0')}';
    return ReadingStatus(
      readToday: false,
      pastWeek: const [],
      pastMonth: const [],
      readDates: const {},
      streak: 0,
      totalReadDays: 0,
      graceCreditsAvailable: 0,
      graceCreditsMonth: defaultMonthKey,
    );
  }

  /// Internal method that always reads from Firestore.
  Future<ReadingStatus> _fetchStatusFromFirestore() async {
    final user = auth.currentUser;
    final today = _dateOnly(nowProvider());
    if (user == null) {
      final defaultMonthKey =
          '${today.year}-${today.month.toString().padLeft(2, '0')}';
      return ReadingStatus(
        readToday: false,
        pastWeek: [],
        pastMonth: [],
        readDates: {},
        streak: 0,
        totalReadDays: 0,
        graceCreditsAvailable: 0,
        graceCreditsMonth: defaultMonthKey,
      );
    }

    try {
      final defaultMonthKey =
          '${today.year}-${today.month.toString().padLeft(2, '0')}';
      final dateKey =
          '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';

      final userDocRef = firestore.collection('users').doc(user.uid);

      // Kick off all reads in parallel.
      final snapshots =
          await Future.wait<DocumentSnapshot<Map<String, dynamic>>>([
        userDocRef.get(),
        userDocRef.collection('reading').doc(dateKey).get(),
        userDocRef.collection('summary').doc('data').get(),
      ], eagerError: true);

      final userDoc = snapshots[0];
      final todayDoc = snapshots[1];
      final summaryDoc = snapshots[2];

      if (!userDoc.exists) {
        try {
          await user.reload();
        } catch (_) {
          // Best effort; ignore network errors when offline.
        }
        final refreshedUser = auth.currentUser;

        await userDocRef.set({
          'name': refreshedUser?.displayName ?? '',
        });
        try {
          await PrivateUserDataService(firestore: firestore)
              .saveEmail(user.uid, refreshedUser?.email);
        } catch (e, st) {
          ErrorLogger.log(e, st);
        }
      }

      bool readToday = false;
      if (todayDoc.exists && todayDoc.data() != null) {
        final data = todayDoc.data()!;
        readToday = data.containsKey('read') ? data['read'] : false;
      }

      if (!summaryDoc.exists || summaryDoc.data() == null) {
        final readingSnapshot = await userDocRef.collection('reading').get();
        final readDates = <DateTime>{};
        for (final doc in readingSnapshot.docs) {
          if (doc.data()['read'] == true) {
            final parsed = DateTime.tryParse(doc.id);
            if (parsed != null) {
              readDates.add(DateTime(parsed.year, parsed.month, parsed.day));
            }
          }
        }
        if (readToday) {
          readDates.add(today);
        } else if (todayDoc.exists && todayDoc.data()?['read'] == false) {
          readDates.remove(today);
        }
        return deriveStatusFromDates(
          readDates: readDates,
          today: today,
        );
      }

      // Load calendar data from summary doc.
      final data = summaryDoc.data() ?? {};
      final streak = (data['streak'] as int?) ?? 0;
      final totalReadDays = (data['totalReadDays'] as int?) ?? 0;
      final graceCreditsRaw = data['graceCreditsAvailable'];
      final graceCreditsAvailable = graceCreditsRaw is int
          ? graceCreditsRaw
          : graceCreditsRaw is num
              ? graceCreditsRaw.toInt()
              : 0;
      final graceCreditsMonth =
          (data['graceCreditsMonth'] as String?) ?? defaultMonthKey;
      var weekDates = List<String>.from(data['pastWeekReadDates'] ?? []);
      weekDates = weekDates.where((d) {
        final parsed = DateTime.tryParse(d);
        if (parsed == null) return false;
        final diff = today.difference(parsed).inDays;
        return diff >= 0 && diff < 7;
      }).toList();
      final savedWeek = List<bool>.filled(7, false, growable: true);
      // Compute this week's Sunday (calendar week: Sunday to Saturday)
      final currentWeekday = today.weekday; // 1 = Mon, ..., 7 = Sun
      final sunday = _shiftDate(today, -(currentWeekday % 7));
      for (int i = 0; i < 7; i++) {
        final date = _shiftDate(sunday, i); // Sunday to Saturday
        final key =
            '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
        savedWeek[i] = weekDates.contains(key);
      }

      final daysInMonth = DateTime(today.year, today.month + 1, 0).day;
      var monthDates = List<String>.from(data['pastMonthReadDates'] ?? []);
      monthDates = monthDates.where((d) {
        final parsed = DateTime.tryParse(d);
        if (parsed == null) return false;
        return parsed.year == today.year && parsed.month == today.month;
      }).toList();

      final monthStatus = <String, bool>{};
      for (final key in monthDates) {
        monthStatus[key] = true;
      }

      if (weekDates.length < 7) {
        // Backfill the past week by querying reading documents directly.
        final weekStatus = await getReadStatusForRange(
          user.uid,
          7,
          referenceDate: today,
        );
        savedWeek.clear();
        for (int i = 0; i < 7; i++) {
          final date = _shiftDate(sunday, i);
          final key =
              '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
          savedWeek.add(weekStatus[key] ?? false);
        }
      }
      if (monthDates.length < daysInMonth) {
        // Backfill the past month similarly.
        final backfillStatus = await getReadStatusForRange(
          user.uid,
          daysInMonth,
          referenceDate: today,
        );
        monthStatus.addAll(backfillStatus);
      }

      final savedMonth = List<bool>.filled(daysInMonth, false, growable: true);
      for (final entry in monthStatus.entries) {
        if (entry.value != true) {
          continue;
        }
        final parsed = DateTime.tryParse(entry.key);
        if (parsed == null) {
          continue;
        }
        if (parsed.year != today.year || parsed.month != today.month) {
          continue;
        }
        final dayIndex = parsed.day - 1;
        if (dayIndex >= 0 && dayIndex < savedMonth.length) {
          savedMonth[dayIndex] = true;
        }
      }

      final readDates = <DateTime>{};
      for (int i = 0; i < savedWeek.length; i++) {
        if (savedWeek[i]) {
          final date = _shiftDate(sunday, i);
          readDates.add(DateTime(date.year, date.month, date.day));
        }
      }
      for (int i = 0; i < savedMonth.length; i++) {
        if (savedMonth[i]) {
          readDates.add(DateTime(today.year, today.month, i + 1));
        }
      }

      return ReadingStatus(
        readToday: readToday,
        pastWeek: savedWeek,
        pastMonth: savedMonth,
        readDates: readDates,
        streak: streak,
        totalReadDays: totalReadDays,
        graceCreditsAvailable: graceCreditsAvailable,
        graceCreditsMonth: graceCreditsMonth,
        longestStreak: (data['longestStreak'] as int?) ?? streak,
      );
    } catch (e, st) {
      if (kDebugMode) {
        debugPrint('Error fetching status: $e');
      }
      ErrorLogger.log(e, st);
      rethrow;
    }
  }

  /// Cleans and updates the summary document without scanning the entire
  /// reading collection.
  Future<SummaryStats> updateSummary() async {
    final user = auth.currentUser;
    final today = _dateOnly(nowProvider());
    if (user == null) {
      final monthKey =
          '${today.year}-${today.month.toString().padLeft(2, '0')}';
      return SummaryStats(
        streak: 0,
        totalReadDays: 0,
        graceCreditsAvailable: 2,
        graceCreditsUsed: 0,
        graceCreditsMonth: monthKey,
        coveredDate: null,
        coveredViaGrace: false,
      );
    }

    try {
      final userDocRef = firestore.collection('users').doc(user.uid);
      final summaryDocRef = userDocRef.collection('summary').doc('data');

      String formatDate(DateTime d) =>
          '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      String formatMonth(DateTime d) =>
          '${d.year}-${d.month.toString().padLeft(2, '0')}';

      // 1. Fetch current summary baseline.
      final summarySnap = await summaryDocRef.get();
      final summaryExists = summarySnap.exists;
      final summaryData = summarySnap.data() ?? {};
      int oldTotalReadDays = (summaryData['totalReadDays'] as int?) ?? 0;
      int oldLongestStreak = (summaryData['longestStreak'] as int?) ?? 0;

      // 2. Fetch logs. If summary is missing, we must do a full scan once.
      // Otherwise, we use a 90-day sliding window.
      final ninetyDaysAgo = today.subtract(const Duration(days: 90));
      final startId = formatDate(ninetyDaysAgo);
      final endId = formatDate(today);

      QuerySnapshot<Map<String, dynamic>> readingSnapshot;
      if (!summaryExists) {
        readingSnapshot = await userDocRef.collection('reading').get();
      } else {
        readingSnapshot = await userDocRef
            .collection('reading')
            .where(FieldPath.documentId, isGreaterThanOrEqualTo: startId)
            .where(FieldPath.documentId, isLessThanOrEqualTo: endId)
            .get();
      }

      final readDateSet = <String>{};
      for (final readDoc in readingSnapshot.docs) {
        if (readDoc.data()['read'] == true) {
          readDateSet.add(readDoc.id);
        }
      }

      // 3. Backfill from read_logs for missing documents in the recent window.
      // This is important for "feed only" reads.
      final missingDateIds = <String>[];
      const checkRange = 90;
      for (int i = 0; i < checkRange; i++) {
        final d = _shiftDate(today, -i);
        final key = formatDate(d);
        if (!readDateSet.contains(key)) {
          missingDateIds.add(key);
        }
      }

      if (missingDateIds.isNotEmpty) {
        // ⚡ Bolt: Use Future.wait to fetch all 30-item chunks concurrently via collectionGroup to avoid N+1 query latency.
        final futures = <Future<QuerySnapshot<Map<String, dynamic>>>>[];
        for (var i = 0; i < missingDateIds.length; i += 30) {
          final batch = missingDateIds.sublist(
            i,
            i + 30 > missingDateIds.length ? missingDateIds.length : i + 30,
          );
          futures.add(
            firestore
                .collectionGroup('entries')
                .where('uid', isEqualTo: user.uid)
                .where('dateId', whereIn: batch)
                .get(),
          );
        }

        try {
          final snapshots = await Future.wait(futures);
          for (final snap in snapshots) {
            for (final doc in snap.docs) {
              final data = doc.data();
              String? dateId = data['dateId'] as String?;
              if (dateId == null) {
                try {
                  dateId = doc.reference.parent.parent?.id;
                } catch (_) {}
              }
              if (dateId != null && data['read'] != false) {
                readDateSet.add(dateId);
              }
            }
          }
        } catch (e, st) {
          // Best effort; log errors but don't fail summary update.
          if (kDebugMode) debugPrint('Backfill check failed: $e');
          ErrorLogger.log(e, st);
        }
      }

      // 4. Update counters.
      if (!summaryExists) {
        oldTotalReadDays = readDateSet.length;
        // Re-calculate the original-style longest streak (no grace credits)
        // only during the initial full scan to match existing expectations.
        if (readDateSet.isNotEmpty) {
          final sortedAll = readDateSet.map(DateTime.parse).toList()..sort();
          int current = 1;
          oldLongestStreak = 1;
          for (int i = 1; i < sortedAll.length; i++) {
            if (sortedAll[i].difference(sortedAll[i - 1]).inDays == 1) {
              current += 1;
            } else {
              current = 1;
            }
            if (current > oldLongestStreak) {
              oldLongestStreak = current;
            }
          }
        }
      } else {
        final todayKey = formatDate(today);
        final pastMonth = List<String>.from(
          summaryData['pastMonthReadDates'] ?? [],
        );
        final wasReadInSummary = pastMonth.contains(todayKey);
        final isReadNow = readDateSet.contains(todayKey);
        if (isReadNow && !wasReadInSummary) {
          oldTotalReadDays += 1;
        } else if (!isReadNow && wasReadInSummary) {
          oldTotalReadDays =
              (oldTotalReadDays - 1).clamp(0, double.infinity).toInt();
        }
      }

      // Re-build recent status maps for the UI.
      final weekStatus = <String, bool>{};
      for (int i = 0; i < 7; i++) {
        final d = _shiftDate(today, -i);
        final key = formatDate(d);
        weekStatus[key] = readDateSet.contains(key);
      }

      final daysInMonth = DateTime(today.year, today.month + 1, 0).day;
      final monthStatus = <String, bool>{};
      for (int i = 0; i < daysInMonth; i++) {
        final d = DateTime(today.year, today.month, i + 1);
        final key = formatDate(d);
        monthStatus[key] = readDateSet.contains(key);
      }

      final pastWeekReadDates =
          weekStatus.entries.where((e) => e.value).map((e) => e.key).toList();
      final pastMonthReadDates =
          monthStatus.entries.where((e) => e.value).map((e) => e.key).toList();

      final sortedDates = readDateSet.map(DateTime.parse).toList()..sort();

      final currentMonthKey = formatMonth(today);
      final summaryComputation = sortedDates.isNotEmpty
          ? _computeStreakAndCredits(
              today: today,
              sortedDates: sortedDates,
              readDateSet: readDateSet,
              formatDate: formatDate,
              formatMonth: formatMonth,
            )
          : _SummaryComputation(
              streak: 0,
              monthLedgers: {
                currentMonthKey: _MonthlyCreditLedger(
                  monthKey: currentMonthKey,
                  monthStart: DateTime(today.year, today.month, 1),
                ),
              },
              coveredDate: null,
              coveredViaGrace: false,
            );

      final currentMonthCredits =
          summaryComputation.monthLedgers[currentMonthKey] ??
              _MonthlyCreditLedger(
                monthKey: currentMonthKey,
                monthStart: DateTime(today.year, today.month, 1),
              );

      final streak = summaryComputation.streak;
      final longestStreak =
          streak > oldLongestStreak ? streak : oldLongestStreak;

      await summaryDocRef.set({
        'streak': streak,
        'pastWeekReadDates': pastWeekReadDates,
        'pastMonthReadDates': pastMonthReadDates,
        'totalReadDays': oldTotalReadDays,
        'longestStreak': longestStreak,
        'graceCreditsMonth': currentMonthKey,
        'graceCreditsAvailable': currentMonthCredits.available(today),
        'graceCreditsUsed': currentMonthCredits.used,
      }, SetOptions(merge: true));

      return SummaryStats(
        streak: streak,
        totalReadDays: oldTotalReadDays,
        graceCreditsAvailable: currentMonthCredits.available(today),
        graceCreditsUsed: currentMonthCredits.used,
        graceCreditsMonth: currentMonthKey,
        coveredDate: summaryComputation.coveredDate,
        coveredViaGrace: summaryComputation.coveredViaGrace,
      );
    } catch (e, st) {
      if (kDebugMode) {
        debugPrint('Failed to update summary: $e');
      }
      ErrorLogger.log(e, st);
      rethrow;
    }
  }

  Future<Map<String, bool>> getReadStatusForRange(
    String uid,
    int daysBack, {
    DateTime? referenceDate,
  }) async {
    final userDocRef = firestore.collection('users').doc(uid);
    final readingCollection = userDocRef.collection('reading');

    final base = referenceDate != null
        ? _dateOnly(referenceDate)
        : _dateOnly(nowProvider());
    final now = base;
    String formatDate(DateTime d) =>
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

    final startDate = _shiftDate(now, -(daysBack - 1));
    final startId = formatDate(startDate);
    final endId = formatDate(now);

    final querySnapshot = await readingCollection
        .where(
          FieldPath.documentId,
          isGreaterThanOrEqualTo: startId,
          isLessThanOrEqualTo: endId,
        )
        .get();

    final status = SplayTreeMap<String, bool>();
    for (int i = 0; i < daysBack; i++) {
      final date = _shiftDate(now, -i);
      status[formatDate(date)] = false;
    }

    for (final doc in querySnapshot.docs) {
      final data = doc.data();
      if (data['read'] == true) {
        status[doc.id] = true;
      }
    }

    // Fill gaps from read_logs where per-user reading docs are missing.
    final missingDateIds = <String>[];
    for (int i = 0; i < daysBack; i++) {
      final date = _shiftDate(now, -i);
      final id = formatDate(date);
      if (status[id] != true) {
        missingDateIds.add(id);
      }
    }

    if (missingDateIds.isNotEmpty) {
      // ⚡ Bolt: Use Future.wait to fetch all 30-item chunks concurrently to avoid N+1 query latency.
      final futures = <Future<QuerySnapshot<Map<String, dynamic>>>>[];
      for (var i = 0; i < missingDateIds.length; i += 30) {
        final batch = missingDateIds.sublist(
          i,
          i + 30 > missingDateIds.length ? missingDateIds.length : i + 30,
        );
        futures.add(
          firestore
              .collectionGroup('entries')
              .where('uid', isEqualTo: uid)
              .where('dateId', whereIn: batch)
              .get(),
        );
      }

      final snapshots = await Future.wait(futures);
      for (final logsSnapshot in snapshots) {
        for (final doc in logsSnapshot.docs) {
          // If the entry has a dateId field use it, otherwise fall back to
          // the parent document id. Entries now live only under per-Group
          // feeds: groups/{gid}/read_log/{dateId}/entries/{uid} (ADR-0004)
          // and the retired read_logs path is gone. Progress entries
          // (groups/{gid}/progress/{dateId}/entries/{uid}) count too, except
          // those a Reschedule moved to a date nobody read on: `read: false`.
          final data = doc.data();
          String? dateId = data['dateId'] as String?;
          if (dateId == null) {
            try {
              dateId = doc.reference.parent.parent?.id;
            } catch (_) {}
          }
          if (dateId != null && data['read'] != false) {
            status[dateId] = true;
          }
        }
      }
    }

    return status;
  }

  static _SummaryComputation _computeStreakAndCredits({
    required DateTime today,
    required List<DateTime> sortedDates,
    required Set<String> readDateSet,
    required String Function(DateTime) formatDate,
    required String Function(DateTime) formatMonth,
  }) {
    final monthLedgers = <String, _MonthlyCreditLedger>{};
    if (sortedDates.isEmpty) {
      return _SummaryComputation(
        streak: 0,
        monthLedgers: monthLedgers,
        coveredDate: null,
        coveredViaGrace: false,
      );
    }

    final start = _dateOnly(sortedDates.first);
    final end = _dateOnly(today);
    if (start.isAfter(end)) {
      return _SummaryComputation(
        streak: 0,
        monthLedgers: monthLedgers,
        coveredDate: null,
        coveredViaGrace: false,
      );
    }

    final totalDays = end.difference(start).inDays;
    var currentStreak = 0;
    DateTime? lastCoveredDate;
    var lastCoverageUsedGrace = false;

    _MonthlyCreditLedger ensureLedger(DateTime date) {
      final key = formatMonth(date);
      return monthLedgers.putIfAbsent(
        key,
        () => _MonthlyCreditLedger(
          monthKey: key,
          monthStart: DateTime(date.year, date.month, 1),
        ),
      );
    }

    for (int offset = 0; offset <= totalDays; offset++) {
      final currentDate = _shiftDate(start, offset);
      final ledger = ensureLedger(currentDate);
      final key = formatDate(currentDate);
      final readToday = readDateSet.contains(key);
      final usedGraceCredit =
          !readToday && currentStreak > 0 && ledger.trySpend(currentDate);
      // Grace credits cover skipped days so the streak advances just like an
      // actual read, while bonus credits remain tied to real read activity.

      if (readToday || usedGraceCredit) {
        currentStreak += 1;
        lastCoveredDate = currentDate;
        lastCoverageUsedGrace = !readToday && usedGraceCredit;
        if (readToday && currentStreak % 15 == 0) {
          ledger.addBonusCredit(currentDate);
        }
      } else if (currentDate.isBefore(today)) {
        // When neither a real read nor a grace credit covers the day, the
        // streak ends and a fresh count starts from the next actual read.
        // We only reset if the day is strictly in the past.
        currentStreak = 0;
      }
    }

    return _SummaryComputation(
      streak: currentStreak,
      monthLedgers: monthLedgers,
      coveredDate: lastCoveredDate,
      coveredViaGrace: lastCoverageUsedGrace,
    );
  }
}

String _formatDateKey(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-'
    '${value.month.toString().padLeft(2, '0')}-'
    '${value.day.toString().padLeft(2, '0')}';

DateTime _dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

DateTime _shiftDate(DateTime value, int days) {
  final normalized = _dateOnly(value);
  return DateTime(normalized.year, normalized.month, normalized.day + days);
}

class _SummaryComputation {
  const _SummaryComputation({
    required this.streak,
    required this.monthLedgers,
    required this.coveredDate,
    required this.coveredViaGrace,
  });

  final int streak;
  final Map<String, _MonthlyCreditLedger> monthLedgers;
  final DateTime? coveredDate;
  final bool coveredViaGrace;
}

class _MonthlyCreditLedger {
  _MonthlyCreditLedger({required this.monthKey, required DateTime monthStart})
      : _credits = Queue<_Credit>() {
    final start = _dateOnly(monthStart);
    _credits.add(_Credit(start));
    _credits.add(_Credit(start));
  }

  final String monthKey;
  final Queue<_Credit> _credits;
  int used = 0;

  void addBonusCredit(DateTime earnedOn) {
    _credits.add(_Credit(_dateOnly(earnedOn)));
  }

  bool trySpend(DateTime day) {
    final date = _dateOnly(day);
    for (final credit in _credits) {
      if (credit.used) {
        continue;
      }
      if (credit.earnedOn.isAfter(date)) {
        return false;
      }
      credit.used = true;
      used += 1;
      return true;
    }
    return false;
  }

  int available(DateTime asOf) {
    final date = _dateOnly(asOf);
    var count = 0;
    for (final credit in _credits) {
      if (credit.used) {
        continue;
      }
      if (credit.earnedOn.isAfter(date)) {
        continue;
      }
      count += 1;
    }
    return count;
  }
}

class _Credit {
  _Credit(DateTime earnedOn) : earnedOn = _dateOnly(earnedOn);

  final DateTime earnedOn;
  bool used = false;
}
