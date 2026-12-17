import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/widgets.dart' show Locale;

import '../l10n/app_localizations.dart';
import '../models/read_through.dart';
import 'error_logger.dart';

/// Announces a detected read-through in the feed.
///
/// The announcement is a field on that day's own feed entry rather than a
/// record of its own: finishing your last chapter *is* reading that day, so
/// the entry already exists or is about to, and riding on it means the
/// milestone reaches the same co-members the entry reaches.
///
/// Only detected read-throughs are ever announced. Hand-entered and migrated
/// records are claims about the past, and the ledger they live in is
/// owner-only, so nothing else can leak here.
/// English strings, for the plain [FeedMilestone] getters.
final AppLocalizations _en = lookupAppLocalizations(const Locale('en'));

class MilestoneAnnouncer {
  MilestoneAnnouncer({
    FirebaseFirestore? firestore,
    List<String> Function()? groupIdsResolver,
  })  : firestore = firestore ?? FirebaseFirestore.instance,
        _groupIdsResolver = groupIdsResolver;

  final FirebaseFirestore firestore;

  /// Resolves the Groups the announcing reader belongs to; the milestone is
  /// fanned out onto every Group's feed entry (ADR-0004). Defaults to reading
  /// memberships from Firestore.
  final List<String> Function()? _groupIdsResolver;

  /// Writes the milestone for [completed] onto today's read-log entry.
  ///
  /// At most one milestone per user per day, which follows from the entry
  /// being unique per user per day — the same grouping that gives the user a
  /// single celebration.
  Future<void> announce({
    required String uid,
    required List<ReadThrough> completed,
    DateTime? now,
  }) async {
    final announceable =
        completed.where((r) => r.source.isAnnounceable).toList();
    if (announceable.isEmpty) return;

    // The testament is what the reader actually finished; a whole Bible that
    // closed alongside it is the bigger news and rides in the same line.
    final testament = announceable.firstWhere(
      (r) => r.scope != ReadThroughScope.wholeBible,
      orElse: () => announceable.first,
    );
    final wholeBible = completed
        .where((r) => r.scope == ReadThroughScope.wholeBible)
        .firstOrNull;

    final date = now ?? DateTime.now();
    final dateKey = '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';

    try {
      final profile = await firestore.collection('users').doc(uid).get();
      final name = (profile.data()?['name'] as String?) ?? '';

      final data = {
        'uid': uid,
        if (name.isNotEmpty) 'name': name,
        'dateId': dateKey,
        'timestamp': Timestamp.fromDate(date),
        'milestone': {
          'scope': testament.scope.id,
          'lapNumber': testament.lapNumber,
          if (wholeBible != null) 'wholeBibleLap': wholeBible.lapNumber,
        },
      };

      // One entry per Group the reader belongs to (ADR-0004), plus the
      // reader's Friend-visible copy (ADR-0012), which exists even with no
      // Groups.
      final groupIds = _groupIdsResolver?.call() ?? await _resolveGroupIds(uid);

      final batch = firestore.batch();
      for (final groupId in groupIds) {
        batch.set(
          firestore
              .collection('groups')
              .doc(groupId)
              .collection('read_log')
              .doc(dateKey)
              .collection('entries')
              .doc(uid),
          data,
          SetOptions(merge: true),
        );
      }
      await batch.commit();
    } catch (e, st) {
      // The read-through is already recorded; a missed announcement is not
      // worth failing the marking over.
      ErrorLogger.log(e, st);
    }
  }

  Future<List<String>> _resolveGroupIds(String uid) async {
    final memberships = await firestore
        .collectionGroup('members')
        .where('uid', isEqualTo: uid)
        .get();
    return memberships.docs
        .map((doc) => doc.reference.parent.parent?.id)
        .whereType<String>()
        .toSet()
        .toList();
  }
}

/// The milestone shown on a feed card, when the entry carries one.
class FeedMilestone {
  final ReadThroughScope scope;
  final int lapNumber;

  /// Set when this marking also closed a whole Bible.
  final int? wholeBibleLap;

  const FeedMilestone({
    required this.scope,
    required this.lapNumber,
    this.wholeBibleLap,
  });

  static FeedMilestone? fromMap(dynamic raw) {
    if (raw is! Map) return null;
    final scope = raw['scope'];
    if (scope is! String) return null;
    return FeedMilestone(
      scope: ReadThroughScope.fromId(scope),
      lapNumber: (raw['lapNumber'] as num?)?.toInt() ?? 1,
      wholeBibleLap: (raw['wholeBibleLap'] as num?)?.toInt(),
    );
  }

  /// "Finished the New Testament", in English. Prefer [headlineIn] for
  /// anything shown.
  String get headline => headlineIn(_en);

  /// "Finished the New Testament", in [l10n]'s language.
  String headlineIn(AppLocalizations l10n) =>
      l10n.milestoneAnnouncerHeadline(scope.id);

  /// "3rd time through · and a 2nd whole Bible", in English. Prefer
  /// [detailIn] for anything shown.
  String get detail => detailIn(_en);

  /// "3rd time through · and a 2nd whole Bible", in [l10n]'s language.
  String detailIn(AppLocalizations l10n) {
    final times = l10n
        .milestoneAnnouncerTimesThrough(ReadThrough.ordinalIn(l10n, lapNumber));
    if (wholeBibleLap == null) return times;
    return l10n.milestoneAnnouncerDetailWithBible(
      times,
      ReadThrough.ordinalIn(l10n, wholeBibleLap!),
    );
  }
}
