import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'group_collections.dart';

/// The reader's daily feed, denormalized per Group (ADR-0004, #801).
///
/// Marking a day writes one entry into every Group the reader belongs to, at
/// `groups/{id}/read_log/{date}/entries/{uid}` — the path the security rules
/// gate with a one-line membership check. A reader with no Groups writes
/// nothing and nothing errors. Reads merge every Group's entries and stream
/// live, so a co-member's mark or Amen appears without a manual refresh.
///
/// The retired global `read_logs` collection is written nowhere; its rules
/// block is gone and its path denies everything.
class ReadLogService {
  /// Creates a [ReadLogService] on [firestore] (defaults to the singleton).
  ReadLogService({FirebaseFirestore? firestore})
      : firestore = firestore ?? FirebaseFirestore.instance;

  /// Firestore used for all feed operations.
  final FirebaseFirestore firestore;

  /// Firestore document id for [date].
  static String dateKeyFor(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  /// Ids of the Groups [uid] belongs to (member or owner).
  Future<List<String>> groupIdsFor(String uid) async {
    try {
      QuerySnapshot<Map<String, dynamic>>? memberSnap;
      try {
        memberSnap = await firestore
            .collectionGroup(GroupCollections.members)
            .where('uid', isEqualTo: uid)
            .get();
      } catch (_) {
        // Offline or missing collection group index.
      }

      QuerySnapshot<Map<String, dynamic>>? ownerSnap;
      try {
        ownerSnap = await firestore
            .collection(GroupCollections.groups)
            .where('ownerUid', isEqualTo: uid)
            .where('deletedAt', isNull: true)
            .get();
      } catch (_) {
        // Offline or missing index.
      }

      final ids = <String>{
        if (memberSnap != null)
          ...memberSnap.docs
              .map((doc) => doc.reference.parent.parent?.id)
              .whereType<String>(),
        if (ownerSnap != null) ...ownerSnap.docs.map((doc) => doc.id),
      };
      return ids.toList();
    } catch (_) {
      return [];
    }
  }

  /// Marks [user] as having read on [date] in every Group they belong to.
  ///
  /// Idempotent: re-marking the same reader and day rewrites the same
  /// documents. A reader with no Groups performs no Group writes — but the
  /// per-user `reading` document is still kept in sync, because streak
  /// calculations read it and Showing up counts without a Plan (#786).
  Future<void> mark(User user, {DateTime? date, String? reading}) async {
    final now = date ?? DateTime.now();
    final dateKey = dateKeyFor(now);
    final data = {
      'uid': user.uid,
      'name': (user.displayName ?? '').split(' ').first,
      'dateId': dateKey,
      'timestamp': Timestamp.now(),
      if (reading != null && reading.trim().isNotEmpty)
        'reading': reading.trim(),
    };

    final groupIds = await groupIdsFor(user.uid);

    // Keep the per-user reading collection in sync for streak calculations.
    final readingRef = firestore
        .collection('users')
        .doc(user.uid)
        .collection('reading')
        .doc(dateKey);
    // `readAt` is when the reader first marked the day. A second mark keeps it,
    // so their usual reading time isn't the time of the last tap. The cache is
    // enough to tell, and doesn't hold up the write on a slow connection.
    var alreadyRead = false;
    try {
      final before =
          await readingRef.get(const GetOptions(source: Source.cache));
      alreadyRead = before.data()?['read'] == true;
    } catch (_) {
      // Not cached: the day has not been marked on this device.
    }
    try {
      await readingRef.set({
        'read': true,
        if (!alreadyRead) 'readAt': data['timestamp'],
      }, SetOptions(merge: true));
    } catch (_) {
      // Best effort; the feed entries below are the primary record.
    }

    final batch = firestore.batch();
    for (final groupId in groupIds) {
      batch.set(
        firestore
            .collection(GroupCollections.groups)
            .doc(groupId)
            .collection(_readLog)
            .doc(dateKey)
            .collection(_entries)
            .doc(user.uid),
        {...data, 'groupId': groupId},
        SetOptions(merge: true),
      );
    }

    await batch.commit();
  }

  /// Removes [user]'s entry for [date] from every Group they belong to and
  /// clears the per-user `reading` document for the day, so the streak
  /// calculations agree.
  ///
  /// Called on unmarking. Best-effort on membership lookup only; the deletes
  /// themselves are awaited so a failed unmark is observable.
  Future<void> clear(User user, {DateTime? date}) async {
    final now = date ?? DateTime.now();
    final dateKey = dateKeyFor(now);

    try {
      await firestore
          .collection('users')
          .doc(user.uid)
          .collection('reading')
          .doc(dateKey)
          .set({'read': false}, SetOptions(merge: true));
    } catch (_) {
      // Best effort; the feed deletions below are the primary record.
    }

    final groupIds = await groupIdsFor(user.uid);

    final batch = firestore.batch();
    for (final groupId in groupIds) {
      batch.delete(
        firestore
            .collection(GroupCollections.groups)
            .doc(groupId)
            .collection(_readLog)
            .doc(dateKey)
            .collection(_entries)
            .doc(user.uid),
      );
    }
    await batch.commit();
  }

  /// Convenience: [entriesForGroups] over the Groups [uid] belongs to.
  Stream<List<String>> entriesForGroupsForUser(
    String uid, {
    required String dateKey,
  }) async* {
    final groupIds = await groupIdsFor(uid);
    yield* entriesForGroups(groupIds, dateKey: dateKey);
  }

  /// Live stream of the uids with an entry on [dateKey] across [groupIds],
  /// deduplicated. Entries appear as their authors mark; likes and other
  /// sub-writes ride on the same snapshot stream. Empty for no Groups.
  Stream<List<String>> entriesForGroups(
    List<String> groupIds, {
    required String dateKey,
  }) {
    if (groupIds.isEmpty) return Stream.value(const <String>[]);

    return Stream<List<String>>.multi((controller) {
      final latest = <String, Set<String>>{
        for (final id in groupIds) id: <String>{},
      };
      final reported = <String>{};

      void emit() {
        if (controller.isClosed) return;
        final merged = <String>{};
        for (final ids in latest.values) {
          merged.addAll(ids);
        }
        controller.add(merged.toList()..sort());
      }

      final subs = <StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>[];
      for (final groupId in groupIds) {
        final sub = firestore
            .collection(GroupCollections.groups)
            .doc(groupId)
            .collection(_readLog)
            .doc(dateKey)
            .collection(_entries)
            .snapshots()
            .listen(
          (snap) {
            latest[groupId] = snap.docs.map((d) => d.id).toSet();
            reported.add(groupId);
            emit();
          },
          onError: (Object e, StackTrace st) {
            latest[groupId] = <String>{};
            reported.add(groupId);
            if (reported.length == groupIds.length) {
              controller.addError(e, st);
            } else {
              emit();
            }
          },
        );
        subs.add(sub);
      }

      controller.onCancel = () {
        for (final sub in subs) {
          unawaited(sub.cancel());
        }
      };
    });
  }

  /// Live stream of the entry documents with an entry on [dateKey] across
  /// [groupIds], deduplicated by uid with the first copy winning (a reader's
  /// entries are identical across Groups). Likes live on each copy, but the
  /// liker resolves the entry through their own Group — the same copy a
  /// co-member resolves when they belong to the same Groups. Empty for no
  /// Groups.
  Stream<List<QueryDocumentSnapshot<Map<String, dynamic>>>>
      entryDocsForGroupsForUser(
    String uid, {
    required String dateKey,
  }) async* {
    final groupIds = await groupIdsFor(uid);
    yield* entryDocsForGroups(groupIds, dateKey: dateKey);
  }

  /// Live stream of the entry documents for [dateKey] across [groupIds],
  /// merged by uid with the first copy winning (the same reader's entries are
  /// identical across Groups). Empty for no Groups.
  Stream<List<QueryDocumentSnapshot<Map<String, dynamic>>>> entryDocsForGroups(
    List<String> groupIds, {
    required String dateKey,
  }) {
    if (groupIds.isEmpty) {
      return Stream.value(
          const <QueryDocumentSnapshot<Map<String, dynamic>>>[]);
    }

    return Stream<List<QueryDocumentSnapshot<Map<String, dynamic>>>>.multi(
      (controller) {
        final latest =
            <String, Map<String, QueryDocumentSnapshot<Map<String, dynamic>>>>{
          for (final id in groupIds)
            id: <String, QueryDocumentSnapshot<Map<String, dynamic>>>{},
        };
        final reported = <String>{};

        void emit() {
          if (controller.isClosed) return;
          final merged =
              <String, QueryDocumentSnapshot<Map<String, dynamic>>>{};
          for (final docs in latest.values) {
            for (final entry in docs.entries) {
              merged.putIfAbsent(entry.key, () => entry.value);
            }
          }
          controller.add(merged.values.toList());
        }

        final subs =
            <StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>[];
        for (final groupId in groupIds) {
          final sub = firestore
              .collection(GroupCollections.groups)
              .doc(groupId)
              .collection(_readLog)
              .doc(dateKey)
              .collection(_entries)
              .snapshots()
              .listen(
            (snap) {
              latest[groupId] = {
                for (final doc in snap.docs) doc.id: doc,
              };
              reported.add(groupId);
              emit();
            },
            onError: (Object e, StackTrace st) {
              latest[groupId] = {};
              reported.add(groupId);
              if (reported.length == groupIds.length) {
                controller.addError(e, st);
              } else {
                emit();
              }
            },
          );
          subs.add(sub);
        }

        controller.onCancel = () {
          for (final sub in subs) {
            unawaited(sub.cancel());
          }
        };
      },
    );
  }
}

const String _readLog = 'read_log';
const String _entries = 'entries';
