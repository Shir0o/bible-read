import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import '../models/group_member_progress.dart';
import '../models/group_plan_config.dart';
import '../models/group_schedule.dart';
import '../models/group.dart';
import '../models/group_call_schedule.dart';
import '../models/circle_member.dart';
import '../models/group_invite.dart';
import '../models/group_member_role.dart';
import 'app_check_service.dart';
import 'circle_service.dart';
import 'error_logger.dart';
import 'group_collections.dart';
import 'join_code_service.dart';
import 'read_through_coordinator.dart';
import 'progress_remap.dart';

export 'group_collections.dart';

/// Provides helper methods for managing reading groups.
class GroupService {
  /// Writes per batched commit. Firestore's hard cap is 500; the headroom
  /// leaves room for a batch to carry an extra write alongside its documents.
  static const int _writeBatchSize = 450;

  /// Member-only subcollection under a Group holding its active invite code
  /// and weekday caller roster.
  static const String privateCollection = 'private';

  /// Document id inside [privateCollection] holding the weekday caller roster.
  static const String callScheduleDocId = 'callSchedule';

  /// Firestore instance used for database operations.
  final FirebaseFirestore firestore;

  /// Credits marked chapters to the reader's testament laps.
  final ReadThroughCoordinator readThroughCoordinator;

  /// Manages per-group join codes.
  final JoinCodeService joinCodeService;

  /// Service managing Circle derivation across shared groups.
  final CircleService circleService;

  /// Creates a [GroupService] using [FirebaseFirestore.instance] by default.
  GroupService({
    FirebaseFirestore? firestore,
    ReadThroughCoordinator? readThroughCoordinator,
    JoinCodeService? joinCodeService,
    CircleService? circleService,
  })  : firestore = firestore ?? FirebaseFirestore.instance,
        readThroughCoordinator = readThroughCoordinator ??
            ReadThroughCoordinator(
              firestore: firestore ?? FirebaseFirestore.instance,
            ),
        joinCodeService = joinCodeService ??
            JoinCodeService(
              firestore: firestore ?? FirebaseFirestore.instance,
            ),
        circleService = circleService ??
            CircleService(
              firestore: firestore ?? FirebaseFirestore.instance,
            );

  static Future<void> _safeLog(Object e, StackTrace? st) async {
    try {
      await ErrorLogger.log(e, st);
    } catch (_) {}
  }

  static String? _resolveDisplayName(Map<String, dynamic> data) {
    final n = (data['name'] as String?)?.trim();
    final dn = (data['displayName'] as String?)?.trim();
    final em = (data['email'] as String?)?.trim();
    if (n != null && n.isNotEmpty) return n;
    if (dn != null && dn.isNotEmpty) return dn;
    if (em != null && em.isNotEmpty) {
      final at = em.indexOf('@');
      return at > 0 ? em.substring(0, at) : em;
    }
    return null;
  }

  /// Create a new group owned by [ownerUid] with [name].
  ///
  /// Returns the id of the created group.
  Future<String> createGroup({
    required String ownerUid,
    required String name,
    bool isPublic = false,
  }) async {
    if (name.trim().isEmpty) {
      throw ArgumentError('Group name cannot be empty');
    }
    try {
      final doc = firestore.collection(GroupCollections.groups).doc();
      await doc.set({
        'name': name.trim(),
        'ownerUid': ownerUid,
        'memberCount': 1,
        'isPublic': isPublic,
      });
      await doc.collection(GroupCollections.members).doc(ownerUid).set({
        'uid': ownerUid,
        'role': 'owner',
        'joinedAt': FieldValue.serverTimestamp(),
      });
      // Best-effort: populate owner's display name and photo on member record.
      try {
        final userSnap =
            await firestore.collection('users').doc(ownerUid).get();
        final data = userSnap.data();
        if (data != null) {
          final chosen = _resolveDisplayName(data);
          final photoUrl = (data['photoURL'] as String?)?.trim();
          final updates = <String, dynamic>{};
          if (chosen != null) updates['name'] = chosen;
          if (photoUrl != null && photoUrl.isNotEmpty) {
            updates['photoUrl'] = photoUrl;
          }
          if (updates.isNotEmpty) {
            await doc
                .collection(GroupCollections.members)
                .doc(ownerUid)
                .set(updates, SetOptions(merge: true));
          }
        }
      } catch (e, st) {
        await _safeLog(e, st);
      }
      // Every new group is shareable: assign its join code. Best-effort —
      // if it fails here the Share code screen fills one in later.
      try {
        await joinCodeService.ensureGroupCode(doc.id);
      } catch (e, st) {
        await _safeLog(e, st);
      }
      return doc.id;
    } catch (e, st) {
      await _safeLog(e, st);
      rethrow;
    }
  }

  /// Join the group with [groupId] as [uid] directly. A private group needs
  /// its [joinCode].
  Future<void> joinGroup({
    required String groupId,
    required String uid,
    required String name,
    String? photoUrl,
    bool? isPublic,
    String? joinCode,
  }) =>
      joinGroupDirectly(
        groupId: groupId,
        uid: uid,
        name: name,
        photoUrl: photoUrl,
        joinCode: joinCode,
      );

  /// Directly add [uid] to the group with [groupId].
  ///
  /// [joinCode] is stored on the membership because the security rules check
  /// it there against the group's current code; members can already read both.
  Future<void> joinGroupDirectly({
    required String groupId,
    required String uid,
    required String name,
    String? photoUrl,
    String? joinCode,
  }) async {
    try {
      final groupRef =
          firestore.collection(GroupCollections.groups).doc(groupId);
      final groupSnap = await groupRef.get();
      if (!groupSnap.exists) {
        throw StateError('Group does not exist');
      }

      final memberRef = groupRef.collection(GroupCollections.members).doc(uid);
      final memberSnap = await memberRef.get();

      if (memberSnap.exists) {
        return; // Already a member
      }

      final data = <String, dynamic>{
        'uid': uid,
        'role': 'member',
        'joinedAt': FieldValue.serverTimestamp(),
      };
      if (name.isNotEmpty) {
        data['name'] = name;
      }
      if (photoUrl != null && photoUrl.isNotEmpty) {
        data['photoUrl'] = photoUrl;
      }
      if (joinCode != null) {
        data['joinCode'] = joinCode;
      }

      final batch = firestore.batch();
      batch.set(memberRef, data, SetOptions(merge: true));
      if (await _ensureMemberCount(groupRef) != null) {
        batch.update(groupRef, {'memberCount': FieldValue.increment(1)});
      }

      // Also delete any existing join request if they had one
      batch.delete(groupRef.collection(GroupCollections.joinRequests).doc(uid));

      await batch.commit();
    } catch (e, st) {
      await _safeLog(e, st);
      rethrow;
    }
  }

  /// Stream of invitations for the user with [uid].
  Stream<List<GroupInvite>> userInvites(String uid) {
    return firestore
        .collectionGroup(GroupCollections.invites)
        .where('recipientUid', isEqualTo: uid)
        .snapshots()
        .map((snap) => snap.docs.map(GroupInvite.fromFirestore).toList());
  }

  /// Respond to a group invitation.
  Future<void> respondToGroupInvite({
    required String groupId,
    required String uid,
    required String name,
    String? photoUrl,
    required bool accept,
  }) async {
    try {
      final groupRef =
          firestore.collection(GroupCollections.groups).doc(groupId);
      final inviteRef = groupRef.collection(GroupCollections.invites).doc(uid);

      if (accept) {
        final inviteSnap = await inviteRef.get();
        if (!inviteSnap.exists) {
          throw StateError('Cannot accept a missing group invite.');
        }
        await joinGroupDirectly(
          groupId: groupId,
          uid: uid,
          name: name,
          photoUrl: photoUrl,
        );
      }
      await inviteRef.delete();
    } catch (e, st) {
      await _safeLog(e, st);
      rethrow;
    }
  }

  /// Leave the group with [groupId] as [uid].
  Future<void> leaveGroup({
    required String groupId,
    required String uid,
  }) async {
    try {
      final groupRef =
          firestore.collection(GroupCollections.groups).doc(groupId);
      final memberRef = groupRef.collection(GroupCollections.members).doc(uid);
      final memberSnap = await memberRef.get();
      if (!memberSnap.exists) {
        return;
      }
      // Only a member may read these, so find them before leaving. Deleting
      // them afterwards keeps the record if leaving fails.
      final ownRefs = await _memberRecordRefs(groupRef, uid);
      await removeMembership(groupId: groupId, uid: uid);

      // Best-effort cleanup.
      try {
        await _deleteInBatches(ownRefs);
      } catch (e, st) {
        await _safeLog(e, st);
      }
    } catch (e, st) {
      await _safeLog(e, st);
      rethrow;
    }
  }

  /// Deletes [uid]'s membership and counts it out of the group in the same
  /// write; the security rules refuse a member who does only one of the two.
  Future<void> removeMembership({
    required String groupId,
    required String uid,
  }) async {
    final groupRef = firestore.collection(GroupCollections.groups).doc(groupId);
    final count = await _ensureMemberCount(groupRef);
    final batch = firestore.batch();
    batch.delete(groupRef.collection(GroupCollections.members).doc(uid));
    if (count != null && count > 0) {
      batch.update(groupRef, {'memberCount': FieldValue.increment(-1)});
    }
    await batch.commit();
  }

  /// Everything [uid] recorded in the group: progress summary, progress
  /// entries with their items, and daily feed entries. Whatever cannot be read
  /// is left out, so it never keeps the reader from leaving.
  Future<List<DocumentReference>> _memberRecordRefs(
    DocumentReference<Map<String, dynamic>> groupRef,
    String uid,
  ) async {
    final refs = <DocumentReference>[];
    try {
      refs.add(
        groupRef
            .collection('progressSummary')
            .doc('data')
            .collection('entries')
            .doc(uid),
      );
      // ⚡ Bolt: Use a hybrid approach for cleanup. Start with collectionGroup for efficiency.
      final entriesSnap = await firestore
          .collectionGroup('entries')
          .where('uid', isEqualTo: uid)
          .where('groupId', isEqualTo: groupRef.id)
          .get();

      final foundEntryRefs = entriesSnap.docs.map((d) => d.reference).toSet();
      final allDateSnaps = await groupRef.collection('progress').get();

      final missingDates = allDateSnaps.docs.where((dateDoc) {
        final entryRef = dateDoc.reference.collection('entries').doc(uid);
        return !foundEntryRefs.contains(entryRef);
      }).toList();

      final fallbackSnaps = <DocumentSnapshot<Map<String, dynamic>>>[];
      if (missingDates.isNotEmpty) {
        const chunkSize = 30;
        for (var i = 0; i < missingDates.length; i += chunkSize) {
          final chunk = missingDates.sublist(
            i,
            i + chunkSize > missingDates.length
                ? missingDates.length
                : i + chunkSize,
          );
          final results = await Future.wait(
            chunk.map(
              (d) => d.reference
                  .collection('entries')
                  .doc(uid)
                  .get()
                  .then<DocumentSnapshot<Map<String, dynamic>>?>((s) => s)
                  .catchError((Object e, StackTrace st) {
                _safeLog(e, st);
                return null;
              }),
            ),
          );
          fallbackSnaps.addAll(
            results.whereType<DocumentSnapshot<Map<String, dynamic>>>(),
          );
        }
      }

      final allRelevantEntrySnaps = [
        ...entriesSnap.docs,
        ...fallbackSnaps.where((s) => s.exists),
      ];

      for (final entrySnap in allRelevantEntrySnaps) {
        refs.add(entrySnap.reference);
      }

      // Fetch items for all found progress entries in parallel chunks. Feed
      // entries have none, and the rules refuse to look for them there.
      final progressEntrySnaps = allRelevantEntrySnaps
          .where((d) => d.reference.path.contains('/progress/'))
          .toList();
      if (progressEntrySnaps.isNotEmpty) {
        const chunkSize = 30;
        for (var i = 0; i < progressEntrySnaps.length; i += chunkSize) {
          final chunk = progressEntrySnaps.sublist(
            i,
            i + chunkSize > progressEntrySnaps.length
                ? progressEntrySnaps.length
                : i + chunkSize,
          );
          final itemSnaps = await Future.wait(
            chunk.map((d) => d.reference.collection('items').get()),
          );
          for (final snap in itemSnaps) {
            for (final doc in snap.docs) {
              refs.add(doc.reference);
            }
          }
        }
      }
    } catch (e, st) {
      await _safeLog(e, st);
    }
    return refs;
  }

  /// Promote the member with [uid] to `admin` when requested by [ownerUid].
  Future<void> promoteToAdmin({
    required String groupId,
    required String ownerUid,
    required String uid,
  }) async {
    try {
      final groupRef =
          firestore.collection(GroupCollections.groups).doc(groupId);
      final groupSnap = await groupRef.get();
      final actualOwner = groupSnap.data()?['ownerUid'] as String?;
      if (actualOwner != ownerUid) {
        throw StateError('Only the group owner can promote admins.');
      }

      if (uid == actualOwner) {
        return;
      }

      final memberRef = groupRef.collection(GroupCollections.members).doc(uid);
      final memberSnap = await memberRef.get();
      if (!memberSnap.exists) {
        throw StateError('Cannot promote a non-member.');
      }
      final currentRole = memberSnap.data()?['role'] as String?;
      if (currentRole == 'admin') {
        return;
      }
      await memberRef.update({'role': 'admin'});
    } catch (e, st) {
      await _safeLog(e, st);
      rethrow;
    }
  }

  /// Demote the member with [uid] from `admin` to `member` when requested by
  /// [ownerUid].
  Future<void> demoteAdmin({
    required String groupId,
    required String ownerUid,
    required String uid,
  }) async {
    try {
      final groupRef =
          firestore.collection(GroupCollections.groups).doc(groupId);
      final groupSnap = await groupRef.get();
      final actualOwner = groupSnap.data()?['ownerUid'] as String?;
      if (actualOwner != ownerUid) {
        throw StateError('Only the group owner can demote admins.');
      }

      if (uid == actualOwner) {
        throw StateError('The owner cannot be demoted.');
      }

      final memberRef = groupRef.collection(GroupCollections.members).doc(uid);
      final memberSnap = await memberRef.get();
      if (!memberSnap.exists) {
        throw StateError('Cannot demote a non-member.');
      }
      final currentRole = memberSnap.data()?['role'] as String?;
      if (currentRole != 'admin') {
        throw StateError('Only admins can be demoted.');
      }
      await memberRef.update({'role': 'member'});
    } catch (e, st) {
      await _safeLog(e, st);
      rethrow;
    }
  }

  /// The group's `memberCount`, counting the members first when it is missing.
  /// Null when there is no count to step: the group is gone, or the caller is
  /// neither owner nor admin and may not write a missing one.
  Future<num?> _ensureMemberCount(
    DocumentReference<Map<String, dynamic>> groupRef,
  ) async {
    final groupSnap = await groupRef.get();
    if (!groupSnap.exists) {
      return null;
    }
    final data = groupSnap.data();
    if (data != null && data.containsKey('memberCount')) {
      return data['memberCount'] as num?;
    }
    try {
      final membersSnap =
          await groupRef.collection(GroupCollections.members).get();
      await groupRef.set({
        'memberCount': membersSnap.docs.length,
      }, SetOptions(merge: true));
      return membersSnap.docs.length;
    } catch (_) {
      return null;
    }
  }

  /// Update or create a [schedule] entry for [groupId].
  Future<void> updateSchedule({
    required String groupId,
    required GroupSchedule schedule,
  }) async {
    // First, write the schedule document. If this fails, bubble up the error.
    try {
      final docId = dateId(schedule.date);
      final utcDate = DateTime.utc(
        schedule.date.year,
        schedule.date.month,
        schedule.date.day,
      );
      await firestore
          .collection(GroupCollections.groups)
          .doc(groupId)
          .collection(GroupCollections.schedule)
          .doc(docId)
          .set({
        'date': Timestamp.fromDate(utcDate),
        'chapters': schedule.chapters,
      });
    } catch (e, st) {
      await _safeLog(e, st);
      rethrow;
    }

    // Best-effort: attempt to notify members. Log failures but do not fail
  }

  /// Update multiple schedule entries for [groupId] using batched writes.
  ///
  /// Split across several commits so a long plan stays under Firestore's
  /// 500-writes-per-batch cap — reading the whole Bible at one chapter a day is
  /// 1,189 days, which a single batch cannot carry.
  Future<void> updateScheduleBatch({
    required String groupId,
    required List<GroupSchedule> schedules,
  }) async {
    if (schedules.isEmpty) return;
    try {
      final scheduleRef = firestore
          .collection(GroupCollections.groups)
          .doc(groupId)
          .collection(GroupCollections.schedule);

      for (var i = 0; i < schedules.length; i += _writeBatchSize) {
        final batch = firestore.batch();
        final end = (i + _writeBatchSize < schedules.length)
            ? i + _writeBatchSize
            : schedules.length;
        for (var j = i; j < end; j++) {
          final schedule = schedules[j];
          batch.set(
            scheduleRef.doc(dateId(schedule.date)),
            schedule.toFirestore(),
          );
        }
        await batch.commit();
      }
    } catch (e, st) {
      await _safeLog(e, st);
      rethrow;
    }
  }

  /// Persist the configuration a group's schedule was generated from.
  ///
  /// Kept alongside the materialised schedule so the plan can be reopened for
  /// editing exactly as it was set — the schedule alone does not record where
  /// the plan started or which days were set by hand.
  Future<void> updatePlanConfig({
    required String groupId,
    required GroupPlanDraft config,
  }) async {
    try {
      await firestore
          .collection(GroupCollections.groups)
          .doc(groupId)
          .set({'planConfig': config.toFirestore()}, SetOptions(merge: true));
    } catch (e, st) {
      await _safeLog(e, st);
      rethrow;
    }
  }

  /// Delete the schedule entries on [dates] for [groupId], along with the
  /// progress recorded against them.
  ///
  /// Used when regenerating a plan leaves days that no longer belong to it.
  Future<void> deleteScheduleDays({
    required String groupId,
    required Iterable<DateTime> dates,
  }) async {
    for (final date in dates) {
      await deleteSchedule(groupId: groupId, date: date);
    }
  }

  /// Delete the schedule entry on [date] for [groupId].
  Future<void> deleteSchedule({
    required String groupId,
    required DateTime date,
  }) async {
    try {
      final docId = dateId(date);
      final groupRef =
          firestore.collection(GroupCollections.groups).doc(groupId);
      // Delete schedule doc
      await groupRef.collection(GroupCollections.schedule).doc(docId).delete();

      // Cleanup any progress entries for this date and update summaries.
      final dateRef = groupRef.collection('progress').doc(docId);
      final entries = await dateRef.collection('entries').get();

      // ⚡ Bolt: Use Future.wait to parallelize deleting progress entries
      // instead of deleting them sequentially.
      await Future.wait(
        entries.docs.map((entry) async {
          final uid = entry.id;
          final cnt = (entry.data()['count'] as num?)?.toInt() ?? 0;
          try {
            if (cnt > 0) {
              // Decrement cached total for this member.
              await groupRef
                  .collection('progressSummary')
                  .doc('data')
                  .collection('entries')
                  .doc(uid)
                  .set({
                'completed': FieldValue.increment(-cnt),
                'uid': uid,
              }, SetOptions(merge: true));
            }
            // Delete items and entry
            final items = await entry.reference.collection('items').get();
            await Future.wait(
              items.docs.map((it) async {
                try {
                  await it.reference.delete();
                } catch (_) {}
              }),
            );
            await entry.reference.delete();
          } catch (e, st) {
            await _safeLog(e, st);
          }
        }),
      );
      // Delete the progress date doc itself
      try {
        await dateRef.delete();
      } catch (_) {}
    } catch (e, st) {
      await _safeLog(e, st);
      rethrow;
    }
  }

  /// Fetch the chapters scheduled for today for [groupId].
  Future<List<String>> fetchTodaysChapters(String groupId) async {
    try {
      final docId = dateId(DateTime.now());
      final doc = await firestore
          .collection(GroupCollections.groups)
          .doc(groupId)
          .collection(GroupCollections.schedule)
          .doc(docId)
          .get();
      if (!doc.exists) return <String>[];
      return GroupSchedule.fromFirestore(doc).chapters;
    } catch (e, st) {
      await _safeLog(e, st);
      return <String>[];
    }
  }

  /// Firestore document id for a schedule or progress date: `YYYY-MM-DD`.
  ///
  /// Zero-padded, so ids sort lexicographically in date order. Callers building
  /// date keys must use this rather than interpolating the parts themselves.
  static String dateId(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Stream of all public groups in the database for discovery. The query
  /// filters on `isPublic` so Firestore can prove the list rule.
  Stream<List<Group>> allGroups() {
    return Stream<List<Group>>.multi((controller) {
      final sub = firestore
          .collection(GroupCollections.groups)
          .where('isPublic', isEqualTo: true)
          .snapshots()
          .listen(
        (snap) async {
          if (controller.isClosed) return;
          try {
            controller.add(snap.docs
                .map(Group.fromFirestore)
                .where((g) => g.deletedAt == null)
                .toList());
          } catch (e, st) {
            await _safeLog(e, st);
            if (!controller.isClosed) controller.add(<Group>[]);
          }
        },
        onError: (e, st) async {
          await _safeLog(e, st);
          if (!controller.isClosed) controller.add(<Group>[]);
        },
      );

      controller.onCancel = () => sub.cancel();
    });
  }

  /// Stream of groups the user with [uid] belongs to or owns.
  Stream<List<Group>> groupsForUser(
    String uid, {
    bool includeFinished = true,
  }) {
    final memberSnaps = firestore
        .collectionGroup(GroupCollections.members)
        .where('uid', isEqualTo: uid)
        .snapshots();

    final ownerSnaps = firestore
        .collection(GroupCollections.groups)
        .where('ownerUid', isEqualTo: uid)
        .where('deletedAt', isNull: true)
        .snapshots();

    return Stream<List<Group>>.multi((controller) {
      var memberGroups = <Group>[];
      var ownerGroups = <Group>[];

      var memberReported = false;
      var ownerReported = false;

      Future<void> emit() async {
        if (!(memberReported && ownerReported)) return;
        if (controller.isClosed) return;
        final merged = <String, Group>{};
        for (final g in memberGroups) {
          merged[g.id] = g;
        }
        for (final g in ownerGroups) {
          merged[g.id] = g;
        }
        if (!controller.isClosed) {
          controller.add(merged.values.toList());
        }
      }

      Future<void> handleMember(
        QuerySnapshot<Map<String, dynamic>> snap,
      ) async {
        try {
          final ids = snap.docs
              .map((doc) => doc.reference.parent.parent?.id)
              .whereType<String>()
              .toList();
          memberGroups = await _fetchGroupsByIds(ids);
        } catch (e, st) {
          await _safeLog(e, st);
          memberGroups = <Group>[];
        }
        memberReported = true;
        await emit();
      }

      Future<void> handleOwner(QuerySnapshot<Map<String, dynamic>> snap) async {
        try {
          ownerGroups = snap.docs.map(Group.fromFirestore).toList();
        } catch (e, st) {
          await _safeLog(e, st);
          ownerGroups = <Group>[];
        }
        ownerReported = true;
        await emit();
      }

      final sub1 = memberSnaps.listen(
        (snap) => unawaited(handleMember(snap)),
        onError: (e, st) async {
          await _safeLog(e, st);
          memberGroups = <Group>[];
          memberReported = true;
          await emit();
        },
      );
      final sub2 = ownerSnaps.listen(
        (snap) => unawaited(handleOwner(snap)),
        onError: (e, st) async {
          await _safeLog(e, st);
          ownerGroups = <Group>[];
          ownerReported = true;
          await emit();
        },
      );

      controller.onCancel = () {
        sub1.cancel();
        sub2.cancel();
      };
    });
  }

  /// Everyone [uid] shares at least one Group with — their Circle, derived
  /// from Group membership at read time (ADR-0003). Never stored: there is
  /// no circle collection. Pending join requests confer nothing.
  Future<Set<String>> circleMemberIds(String uid) =>
      circleService.fetchCircleMemberIds(uid);

  /// Backward-compatible alias for [circleMemberIds].
  Future<Set<String>> fetchCircleMemberIds(String uid) =>
      circleService.fetchCircleMemberIds(uid);

  /// Live stream of the reader's Circle (ADR-0003): the co-members of every
  /// Group [uid] belongs to, deduplicated by uid. A person in two shared
  /// Groups appears once, carrying both Group ids. The reader is excluded —
  /// Circle is who you read *with*; the reader renders their own row. No
  /// Groups yields an empty list, not an error.
  Stream<List<CircleMember>> circleMembers(String uid) =>
      circleService.watchCircleMembers(uid);

  /// Live stream of the reader's Circle (ADR-0003).
  Stream<List<CircleMember>> watchCircleMembers(String uid) =>
      circleService.watchCircleMembers(uid);

  /// Stream of the `YYYY-MM-DD` ids [uid] has completed in [groupId]'s
  /// schedule, read from `progress/{dateId}/entries/{uid}` (count > 0 or
  /// done). This is how a Circle row learns a co-member's Plan reading.
  Stream<Set<String>> memberCompletedDates(String groupId, String uid) =>
      circleService.memberCompletedDates(groupId, uid);

  /// Stream of member display names for [groupId].
  Stream<List<String>> memberNames(String groupId) {
    final snaps = firestore
        .collection(GroupCollections.groups)
        .doc(groupId)
        .collection(GroupCollections.members)
        .snapshots()
        .handleError((e, st) {
      unawaited(_safeLog(e, st));
      throw e;
    });
    return snaps.asyncMap((snap) async {
      try {
        final names = <String>[];
        final missingUids = <String>[];

        for (final doc in snap.docs) {
          final data = doc.data();
          final name = data['name'] as String?;
          if (name != null && name.isNotEmpty) {
            names.add(name);
            continue;
          }

          final uid = data['uid'] as String?;
          if (uid != null && uid.isNotEmpty) {
            missingUids.add(uid);
          }
        }

        // ⚡ Bolt: Fetch missing users in parallel to reduce N+1 queries.
        // Use mapped gets to avoid limit constraints and reduce query payload size.
        final chunkedFutures =
            <Future<List<DocumentSnapshot<Map<String, dynamic>>>>>[];
        for (var i = 0; i < missingUids.length; i += 30) {
          final batch = missingUids.sublist(
            i,
            i + 30 > missingUids.length ? missingUids.length : i + 30,
          );
          chunkedFutures.add(
            Future.wait(
              batch.map((uid) => firestore.collection('users').doc(uid).get()),
            ),
          );
        }

        final results = await Future.wait(chunkedFutures);
        for (final chunkResults in results) {
          for (final user in chunkResults) {
            if (!user.exists) continue;
            final chosen = _resolveDisplayName(user.data()!);
            if (chosen != null) {
              names.add(chosen);
            }
          }
        }

        return names;
      } catch (e, st) {
        await _safeLog(e, st);
        return <String>[];
      }
    });
  }

  /// Stream of daily completion progress for members of [groupId].
  Stream<List<GroupMemberProgressData>> memberDailyCompletion(
    String groupId, {
    DateTime? date,
    String? includeUid,
  }) {
    final targetDate = date ?? DateTime.now();
    final dateId = GroupService.dateId(targetDate);

    final membersSnaps = firestore
        .collection(GroupCollections.groups)
        .doc(groupId)
        .collection(GroupCollections.members)
        .snapshots()
        .handleError((e, st) {
      unawaited(_safeLog(e, st));
      throw e;
    });

    // Group-scoped per-date entries marking completion
    final progressSnaps = firestore
        .collection(GroupCollections.groups)
        .doc(groupId)
        .collection('progress')
        .doc(dateId)
        .collection('entries')
        .snapshots();

    return Stream<List<GroupMemberProgressData>>.multi((controller) {
      QuerySnapshot<Map<String, dynamic>>? latestMembers;
      QuerySnapshot<Map<String, dynamic>>? latestProgress;
      bool progressDenied = false;

      Future<void> emit() async {
        if (controller.isClosed) return;
        final members = latestMembers;
        final progress = latestProgress;
        if (members == null) return;

        try {
          if (progress == null && progressDenied) {
            // Treat as no completed entries visible; emit zeros for all members.
            final order = <String>[];
            final providedNames = <String, String>{};
            for (final doc in members.docs) {
              final data = doc.data();
              final uid = (data['uid'] as String?) ?? doc.id;
              if (uid.isEmpty) continue;
              order.add(uid);
              final name = data['name'] as String?;
              if (name != null && name.isNotEmpty) {
                providedNames[uid] = name;
              }
            }
            final resolved = await _fetchUserInfos(
              order.where((uid) => !providedNames.containsKey(uid)).toList(),
            );
            if (controller.isClosed) return;
            controller.add([
              for (final uid in order)
                GroupMemberProgressData(
                  uid: uid,
                  name: providedNames[uid] ?? resolved[uid]?.name ?? uid,
                  photoUrl: resolved[uid]?.photoUrl,
                  completion: 0.0,
                ),
            ]);
            return;
          }
          if (progress == null) return;
          final list = await _buildMemberDailyCompletion(
            members,
            progress,
            includeUid,
            groupId: groupId,
            date: targetDate,
          );
          if (!controller.isClosed) {
            controller.add(list);
          }
        } catch (e, st) {
          await _safeLog(e, st);
          if (!controller.isClosed) {
            controller.addError(e, st);
          }
        }
      }

      final memberSub = membersSnaps.listen(
        (snap) {
          latestMembers = snap;
          unawaited(emit());
        },
        onError: (e, st) {
          if (!controller.isClosed) controller.addError(e, st);
        },
      );

      final progSub = progressSnaps.listen(
        (snap) {
          latestProgress = snap;
          progressDenied = false;
          unawaited(emit());
        },
        onError: (e, st) async {
          await _safeLog(e, st);
          progressDenied = true;
          latestProgress = null;
          unawaited(emit());
        },
      );

      controller
        ..onListen = () {
          if (latestMembers != null &&
              (latestProgress != null || progressDenied)) {
            unawaited(emit());
          }
        }
        ..onCancel = () {
          memberSub.cancel();
          progSub.cancel();
        };
    });
  }

  /// Stream of overall completion across all scheduled chapters for the group.
  /// Completion is computed as sum(checked items) / sum(total scheduled items).
  Stream<List<GroupMemberProgressData>> memberOverallCompletion(
    String groupId, {
    String? includeUid,
  }) {
    final membersSnaps = firestore
        .collection(GroupCollections.groups)
        .doc(groupId)
        .collection(GroupCollections.members)
        .snapshots()
        .handleError((e, st) {
      unawaited(_safeLog(e, st));
      throw e;
    });

    final scheduleSnaps = firestore
        .collection(GroupCollections.groups)
        .doc(groupId)
        .collection(GroupCollections.schedule)
        .snapshots()
        .handleError((e, st) {
      unawaited(_safeLog(e, st));
      throw e;
    });

    final entriesSnaps = firestore
        .collection(GroupCollections.groups)
        .doc(groupId)
        .collection('progressSummary')
        .doc('data')
        .collection('entries')
        .snapshots()
        .handleError((e, st) {
      unawaited(_safeLog(e, st));
      throw e;
    });

    return Stream<List<GroupMemberProgressData>>.multi((controller) {
      QuerySnapshot<Map<String, dynamic>>? latestMembers;
      QuerySnapshot<Map<String, dynamic>>? latestSchedule;
      QuerySnapshot<Map<String, dynamic>>? latestEntries;

      Future<void> emit() async {
        if (latestMembers == null ||
            latestSchedule == null ||
            latestEntries == null) {
          return;
        }
        try {
          // Build order and names similar to daily completion.
          final order = <String>[];
          final providedNames = <String, String>{};
          final providedPhotos = <String, String>{};
          final missingUids = <String>[];
          for (final doc in latestMembers!.docs) {
            final data = doc.data();
            final uid = (data['uid'] as String?) ?? doc.id;
            if (uid.isEmpty) continue;
            order.add(uid);
            final name = data['name'] as String?;
            if (name != null && name.isNotEmpty) {
              providedNames[uid] = name;
            } else {
              missingUids.add(uid);
            }
            final photoUrl = data['photoUrl'] as String?;
            if (photoUrl != null && photoUrl.isNotEmpty) {
              providedPhotos[uid] = photoUrl;
            }
          }

          // Include owner if missing
          try {
            final groupSnap = await firestore
                .collection(GroupCollections.groups)
                .doc(groupId)
                .get();
            final ownerUid = groupSnap.data()?['ownerUid'] as String?;
            if (ownerUid != null &&
                ownerUid.isNotEmpty &&
                !order.contains(ownerUid)) {
              order.add(ownerUid);
              missingUids.add(ownerUid);
            }
          } catch (e, st) {
            await _safeLog(e, st);
          }

          if (includeUid != null &&
              includeUid.isNotEmpty &&
              !order.contains(includeUid)) {
            order.add(includeUid);
            missingUids.add(includeUid);
          }

          final resolvedInfos = await _fetchUserInfos(missingUids);

          // Total scheduled items = sum of all chapter counts.
          int totalItems = 0;
          for (final doc in latestSchedule!.docs) {
            final ch = (doc.data()['chapters'] as List?)?.length ?? 0;
            totalItems += ch;
          }
          if (totalItems == 0) {
            if (!controller.isClosed) {
              controller.add([
                for (final uid in order)
                  GroupMemberProgressData(
                    uid: uid,
                    name: providedNames[uid] ?? resolvedInfos[uid]?.name ?? uid,
                    photoUrl:
                        providedPhotos[uid] ?? resolvedInfos[uid]?.photoUrl,
                    completion: 0.0,
                  ),
              ]);
            }
            return;
          }

          // Sum counts per uid from entries.
          final counts = <String, int>{};
          for (final e in latestEntries!.docs) {
            final data = e.data();
            final uid = e.id;
            if (uid.isEmpty) continue;
            final c = (data['completed'] as num?)?.toInt();
            if (c == null) continue;
            counts[uid] = c;
          }

          if (!controller.isClosed) {
            controller.add([
              for (final uid in order)
                GroupMemberProgressData(
                  uid: uid,
                  name: providedNames[uid] ?? resolvedInfos[uid]?.name ?? uid,
                  photoUrl: providedPhotos[uid] ?? resolvedInfos[uid]?.photoUrl,
                  completion: ((counts[uid] ?? 0) / totalItems).clamp(0.0, 1.0),
                ),
            ]);
          }
        } catch (e, st) {
          await _safeLog(e, st);
          if (!controller.isClosed) controller.addError(e, st);
        }
      }

      final subMembers = membersSnaps.listen(
        (snap) {
          latestMembers = snap;
          unawaited(emit());
        },
        onError: (e, st) {
          if (!controller.isClosed) controller.addError(e, st);
        },
      );
      final subSched = scheduleSnaps.listen(
        (snap) {
          latestSchedule = snap;
          unawaited(emit());
        },
        onError: (e, st) {
          if (!controller.isClosed) controller.addError(e, st);
        },
      );
      final subEntries = entriesSnaps.listen(
        (snap) {
          latestEntries = snap;
          unawaited(emit());
        },
        onError: (e, st) {
          if (!controller.isClosed) controller.addError(e, st);
        },
      );

      controller.onCancel = () {
        subMembers.cancel();
        subSched.cancel();
        subEntries.cancel();
      };
    });
  }

  /// Fetch a limited list of members for a group, including their display names
  /// and photo URLs. Useful for displaying group cards.
  Future<List<GroupMemberProgressData>> getGroupMembersBasic(
    String groupId, {
    int limit = 4,
  }) async {
    try {
      final membersRef = firestore
          .collection(GroupCollections.groups)
          .doc(groupId)
          .collection(GroupCollections.members);

      final snap = await membersRef.limit(limit).get();

      final order = <String>[];
      final providedNames = <String, String>{};
      final providedPhotos = <String, String>{};
      final missingUids = <String>[];

      for (final doc in snap.docs) {
        final data = doc.data();
        final uid = (data['uid'] as String?) ?? doc.id;
        if (uid.isEmpty) continue;
        order.add(uid);

        final name = data['name'] as String?;
        if (name != null && name.isNotEmpty) {
          providedNames[uid] = name;
        } else {
          missingUids.add(uid);
        }
        final photoUrl = data['photoUrl'] as String?;
        if (photoUrl != null && photoUrl.isNotEmpty) {
          providedPhotos[uid] = photoUrl;
        }
      }

      final resolvedInfos = await _fetchUserInfos(missingUids);

      return [
        for (final uid in order)
          GroupMemberProgressData(
            uid: uid,
            name: providedNames[uid] ?? resolvedInfos[uid]?.name ?? uid,
            photoUrl: providedPhotos[uid] ?? resolvedInfos[uid]?.photoUrl,
            completion: 0.0,
          ),
      ];
    } catch (e, st) {
      await _safeLog(e, st);
      return [];
    }
  }

  Future<List<GroupMemberProgressData>> _buildMemberDailyCompletion(
    QuerySnapshot<Map<String, dynamic>> membersSnap,
    QuerySnapshot<Map<String, dynamic>> progressSnap,
    String? includeUid, {
    required String groupId,
    required DateTime date,
  }) async {
    final order = <String>[];
    final providedNames = <String, String>{};
    final providedPhotos = <String, String>{};
    final missingUids = <String>[];

    for (final doc in membersSnap.docs) {
      final data = doc.data();
      final uid = (data['uid'] as String?) ?? doc.id;
      if (uid.isEmpty) {
        continue;
      }
      order.add(uid);
      final name = data['name'] as String?;
      if (name != null && name.isNotEmpty) {
        providedNames[uid] = name;
      } else {
        missingUids.add(uid);
      }
      final photoUrl = data['photoUrl'] as String?;
      if (photoUrl != null && photoUrl.isNotEmpty) {
        providedPhotos[uid] = photoUrl;
      }
    }

    // Always include the group owner in the member list even if no
    // membership document exists (for older data).
    try {
      final groupSnap = await firestore
          .collection(GroupCollections.groups)
          .doc(groupId)
          .get();
      final ownerUid = groupSnap.data()?['ownerUid'] as String?;
      if (ownerUid != null &&
          ownerUid.isNotEmpty &&
          !order.contains(ownerUid)) {
        order.add(ownerUid);
        missingUids.add(ownerUid);
      }
    } catch (e, st) {
      await _safeLog(e, st);
    }

    // Ensure current user (admin/owner) appears even if not in members.
    if (includeUid != null &&
        includeUid.isNotEmpty &&
        !order.contains(includeUid)) {
      order.add(includeUid);
      missingUids.add(includeUid);
    }

    final resolvedInfos = await _fetchUserInfos(missingUids);

    // Determine total schedule items (chapters) for the date.
    final dateId = GroupService.dateId(date);
    final schedDoc = await firestore
        .collection(GroupCollections.groups)
        .doc(groupId)
        .collection(GroupCollections.schedule)
        .doc(dateId)
        .get();
    final chapters = (schedDoc.data()?['chapters'] as List?)?.length ?? 0;
    final totalItems = chapters;
    if (totalItems == 0) {
      return [
        for (final uid in order)
          GroupMemberProgressData(
            uid: uid,
            name: providedNames[uid] ?? resolvedInfos[uid]?.name ?? uid,
            photoUrl: providedPhotos[uid] ?? resolvedInfos[uid]?.photoUrl,
            completion: 0.0,
          ),
      ];
    }

    // Compute completion as itemsChecked / totalItems.
    // We assume the 'count' field on the entry document is accurate.
    // This avoids N+1 queries to fetch the 'items' subcollection.
    final counts = <String, int>{};
    for (final doc in progressSnap.docs) {
      final uid = doc.id;
      final data = doc.data();
      final count = (data['count'] as num?)?.toInt();
      if (count != null) {
        counts[uid] = count;
      }
    }

    return [
      for (final uid in order)
        GroupMemberProgressData(
          uid: uid,
          name: providedNames[uid] ?? resolvedInfos[uid]?.name ?? uid,
          photoUrl: providedPhotos[uid] ?? resolvedInfos[uid]?.photoUrl,
          completion: ((counts[uid] ?? 0) / totalItems).clamp(0.0, 1.0),
        ),
    ];
  }

  Future<Map<String, _UserInfo>> _fetchUserInfos(List<String> uids) async {
    if (uids.isEmpty) {
      return <String, _UserInfo>{};
    }

    final uniqueUids = uids.toSet().toList();
    // ⚡ Bolt: Fetch missing users in parallel to reduce N+1 queries.
    // Use mapped gets to avoid limit constraints and reduce query payload size.
    final futures = <Future<List<DocumentSnapshot<Map<String, dynamic>>>>>[];
    for (var i = 0; i < uniqueUids.length; i += 30) {
      final end = i + 30 > uniqueUids.length ? uniqueUids.length : i + 30;
      final batch = uniqueUids.sublist(i, end);
      futures.add(
        Future.wait(
          batch.map((uid) => firestore.collection('users').doc(uid).get()),
        ),
      );
    }

    final infos = <String, _UserInfo>{};
    if (futures.isEmpty) {
      return infos;
    }

    final results = await Future.wait(futures);
    for (final chunkResults in results) {
      for (final user in chunkResults) {
        if (!user.exists) continue;
        final data = user.data()!;
        final chosen = _resolveDisplayName(data);
        final photoUrl = (data['photoURL'] as String?)?.trim();
        if (chosen != null) {
          infos[user.id] = _UserInfo(chosen, photoUrl);
        }
      }
    }
    return infos;
  }

  /// Stream of schedule entries for [groupId] ordered by date.
  Stream<List<GroupSchedule>> schedule(String groupId) {
    final snaps = firestore
        .collection(GroupCollections.groups)
        .doc(groupId)
        .collection(GroupCollections.schedule)
        .orderBy('date')
        .snapshots()
        .handleError((e, st) {
      unawaited(_safeLog(e, st));
      throw e;
    });
    return snaps.asyncMap((snap) async {
      try {
        return snap.docs.map(GroupSchedule.fromFirestore).toList();
      } catch (e, st) {
        await _safeLog(e, st);
        return <GroupSchedule>[];
      }
    });
  }

  /// Update the group's display name.
  Future<void> updateGroupName({
    required String groupId,
    required String name,
  }) async {
    try {
      await firestore.collection(GroupCollections.groups).doc(groupId).set({
        'name': name,
      }, SetOptions(merge: true));
    } catch (e, st) {
      await _safeLog(e, st);
      rethrow;
    }
  }

  /// Update the group's public status.
  Future<void> updateGroupPublicStatus({
    required String groupId,
    required bool isPublic,
  }) async {
    try {
      await firestore.collection(GroupCollections.groups).doc(groupId).set({
        'isPublic': isPublic,
      }, SetOptions(merge: true));
    } catch (e, st) {
      await _safeLog(e, st);
      rethrow;
    }
  }

  DocumentReference<Map<String, dynamic>> _callScheduleRef(String groupId) =>
      firestore
          .collection(GroupCollections.groups)
          .doc(groupId)
          .collection(privateCollection)
          .doc(callScheduleDocId);

  /// Replace the group's weekly caller roster.
  ///
  /// The roster lives in the member-only `private/callSchedule` document.
  /// `callRemindersEnabled` mirrors whether any weekday has a caller on the
  /// root document so the scheduled reminder function can query only Groups
  /// that need it, and any legacy root `callSchedule` is removed as part of
  /// the write.
  Future<void> updateCallSchedule({
    required String groupId,
    required GroupCallSchedule schedule,
  }) async {
    try {
      final groupRef =
          firestore.collection(GroupCollections.groups).doc(groupId);
      final scheduleRef = _callScheduleRef(groupId);
      await firestore.runTransaction((tx) async {
        tx.set(scheduleRef, schedule.toMap());
        tx.set(
          groupRef,
          {
            'callRemindersEnabled': schedule.isNotEmpty,
            'callSchedule': FieldValue.delete(),
          },
          SetOptions(merge: true),
        );
      });
    } catch (e, st) {
      await _safeLog(e, st);
      rethrow;
    }
  }

  /// Stream of the group's weekly caller roster from its member-only document.
  ///
  /// If the private document does not exist yet, lazily migrates a legacy
  /// root `callSchedule` (removing the root field in the same transaction).
  Stream<GroupCallSchedule> callSchedule(String groupId) {
    final ref = _callScheduleRef(groupId);
    return ref.snapshots().asyncMap((snap) async {
      try {
        if (snap.exists) return GroupCallSchedule.fromMap(snap.data());
        return await _migrateLegacyCallSchedule(groupId);
      } catch (e, st) {
        await _safeLog(e, st);
        rethrow;
      }
    });
  }

  /// One-shot read of the group's weekly caller roster, lazily migrating a
  /// legacy root `callSchedule` when the private document is absent.
  Future<GroupCallSchedule> fetchCallSchedule(String groupId) async {
    try {
      final snap = await _callScheduleRef(groupId).get();
      if (snap.exists) return GroupCallSchedule.fromMap(snap.data());
      return await _migrateLegacyCallSchedule(groupId);
    } catch (e, st) {
      await _safeLog(e, st);
      rethrow;
    }
  }

  Future<GroupCallSchedule> _migrateLegacyCallSchedule(String groupId) async {
    final groupRef = firestore.collection(GroupCollections.groups).doc(groupId);
    final scheduleRef = _callScheduleRef(groupId);
    return firestore.runTransaction<GroupCallSchedule>((tx) async {
      final scheduleSnap = await tx.get(scheduleRef);
      final groupSnap = await tx.get(groupRef);
      final data = groupSnap.data();
      final hasLegacy = data != null && data.containsKey('callSchedule');

      if (scheduleSnap.exists) {
        if (hasLegacy) {
          tx.update(groupRef, {'callSchedule': FieldValue.delete()});
        }
        return GroupCallSchedule.fromMap(scheduleSnap.data());
      }
      if (!groupSnap.exists) return GroupCallSchedule.empty;

      final legacy = data?['callSchedule'];
      final parsed = GroupCallSchedule.fromMap(legacy);
      if (hasLegacy && legacy is Map && parsed.isNotEmpty) {
        tx.set(scheduleRef, Map<String, dynamic>.from(legacy));
        tx.update(groupRef, {'callSchedule': FieldValue.delete()});
        return parsed;
      }
      if (hasLegacy) {
        tx.update(groupRef, {'callSchedule': FieldValue.delete()});
      }
      return GroupCallSchedule.empty;
    });
  }

  /// Remove a member from the group.
  Future<void> kickMember({
    required String groupId,
    required String uid,
  }) async {
    // Re-use leaveGroup logic as it handles cleanup.
    return leaveGroup(groupId: groupId, uid: uid);
  }

  /// Stream of group members with their roles and profile basics, ordered
  /// owner → admin → member then by name.
  Stream<List<GroupMemberRole>> membersWithRoles(String groupId) {
    return firestore
        .collection(GroupCollections.groups)
        .doc(groupId)
        .collection(GroupCollections.members)
        .snapshots()
        .map((snap) {
      final members = snap.docs.map(GroupMemberRole.fromFirestore).toList();
      members.sort((a, b) {
        final byRole = a.roleRank.compareTo(b.roleRank);
        if (byRole != 0) return byRole;
        return (a.name ?? '').toLowerCase().compareTo(
              (b.name ?? '').toLowerCase(),
            );
      });
      return members;
    });
  }

  /// Sets whether [uid] agreed to let the Group's caller mark their Reading
  /// after a call. The security rules allow only the member to change this.
  Future<void> setCallerCheckIn({
    required String groupId,
    required String uid,
    required bool enabled,
  }) async {
    try {
      await firestore
          .collection(GroupCollections.groups)
          .doc(groupId)
          .collection(GroupCollections.members)
          .doc(uid)
          .set({'callerCheckIn': enabled}, SetOptions(merge: true));
    } catch (e, st) {
      await _safeLog(e, st);
      rethrow;
    }
  }

  /// Stream of pending invitations for [groupId], most recent first.
  Stream<List<GroupInvite>> pendingInvites(String groupId) {
    return firestore
        .collection(GroupCollections.groups)
        .doc(groupId)
        .collection(GroupCollections.invites)
        .snapshots()
        .map((snap) {
      final invites = snap.docs.map(GroupInvite.fromFirestore).toList();
      invites.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      return invites;
    });
  }

  /// Cancel a pending invitation. Only owners/admins may do this (enforced by
  /// Firestore rules).
  Future<void> cancelInvite({
    required String groupId,
    required String inviteeUid,
  }) async {
    try {
      await firestore
          .collection(GroupCollections.groups)
          .doc(groupId)
          .collection(GroupCollections.invites)
          .doc(inviteeUid)
          .delete();
    } catch (e, st) {
      await _safeLog(e, st);
      rethrow;
    }
  }

  /// Transfer ownership of [groupId] from [currentOwnerUid] to [newOwnerUid].
  ///
  /// Atomically sets the group's `ownerUid`, promotes the new owner's member
  /// record to `owner`, and demotes the previous owner to `admin`.
  Future<void> transferOwnership({
    required String groupId,
    required String currentOwnerUid,
    required String newOwnerUid,
  }) async {
    if (currentOwnerUid == newOwnerUid) return;
    try {
      final groupRef =
          firestore.collection(GroupCollections.groups).doc(groupId);
      final groupSnap = await groupRef.get();
      final actualOwner = groupSnap.data()?['ownerUid'] as String?;
      if (actualOwner != currentOwnerUid) {
        throw StateError('Only the group owner can transfer ownership.');
      }

      final membersRef = groupRef.collection(GroupCollections.members);
      final newOwnerRef = membersRef.doc(newOwnerUid);
      final newOwnerSnap = await newOwnerRef.get();
      if (!newOwnerSnap.exists) {
        throw StateError('Cannot transfer ownership to a non-member.');
      }

      final batch = firestore.batch();
      batch.update(groupRef, {'ownerUid': newOwnerUid});
      batch.update(newOwnerRef, {'role': 'owner'});
      batch.update(membersRef.doc(currentOwnerUid), {'role': 'admin'});
      await batch.commit();
    } catch (e, st) {
      await _safeLog(e, st);
      rethrow;
    }
  }

  /// Permanently delete a group and its subcollections. Only the owner should
  /// call this. Rules enforce permissions; we also verify on the client.
  Future<void> deleteGroup({
    required String groupId,
    required String ownerUid,
  }) async {
    final groupRef = firestore.collection(GroupCollections.groups).doc(groupId);
    try {
      final snap = await groupRef.get();
      final data = snap.data();
      if (data == null || data['ownerUid'] != ownerUid) {
        throw StateError('Only the group owner can delete this group.');
      }

      // Track failures to decide if we can delete the root document
      final failures = <String>[];

      // 1. Retire join-code lookups and the private code document while the
      // caller's membership document still exists. joinCodes delete requires
      // isGroupMember(), and the code lives in private/code.
      final codesToRetire = <String>{};
      final legacyJoinCode = data['joinCode'];
      if (legacyJoinCode is String && legacyJoinCode.isNotEmpty) {
        codesToRetire.add(legacyJoinCode);
      }
      try {
        final codeRef = groupRef
            .collection(JoinCodeService.privateCollection)
            .doc(JoinCodeService.codeDocId);
        final codeSnap = await codeRef.get();
        final activeCode = codeSnap.data()?['code'];
        if (activeCode is String && activeCode.isNotEmpty) {
          codesToRetire.add(activeCode);
        }
        if (codeSnap.exists) {
          await codeRef.delete();
        }
        final callScheduleRef = _callScheduleRef(groupId);
        final callScheduleSnap = await callScheduleRef.get();
        if (callScheduleSnap.exists) {
          await callScheduleRef.delete();
        }
      } catch (e, st) {
        failures.add('private');
        await _safeLog(e, st);
      }
      if (codesToRetire.isNotEmpty) {
        try {
          final lookupRefs = <DocumentReference>[];
          for (final code in codesToRetire) {
            final lookupRef =
                firestore.collection(JoinCodeService.collection).doc(code);
            final lookupSnap = await lookupRef.get();
            if (lookupSnap.exists && lookupSnap.data()?['groupId'] == groupId) {
              lookupRefs.add(lookupRef);
            }
          }
          if (lookupRefs.isNotEmpty) {
            await _deleteInBatches(lookupRefs);
          }
        } catch (e, st) {
          failures.add('joinCodes');
          await _safeLog(e, st);
        }
      }

      // 2. Progress entries, their per-chapter items, and date docs
      final progressDateIds = <String>{};
      try {
        final refsToDelete = <DocumentReference>[];
        final progressDates = await groupRef.collection('progress').get();
        final allDateDocs = progressDates.docs;
        for (final dateDoc in allDateDocs) {
          progressDateIds.add(dateDoc.id);
        }

        // Iterate per-date in chunks. This covers both modern entries (with groupId)
        // and legacy ones, so a separate collectionGroup query would be redundant.
        const chunkSize = 50;
        final entryRefs = <DocumentReference>[];
        for (var i = 0; i < allDateDocs.length; i += chunkSize) {
          final chunk = allDateDocs.sublist(
            i,
            i + chunkSize > allDateDocs.length
                ? allDateDocs.length
                : i + chunkSize,
          );

          final entriesSnapshots = await Future.wait(
            chunk.map((d) async {
              try {
                return await d.reference.collection('entries').get();
              } catch (e, st) {
                await _safeLog(e, st);
                return null;
              }
            }),
          );

          for (final snap in entriesSnapshots) {
            if (snap != null) {
              for (final entryDoc in snap.docs) {
                entryRefs.add(entryDoc.reference);
                final dateId = entryDoc.data()['dateId'];
                if (dateId is String && dateId.isNotEmpty) {
                  progressDateIds.add(dateId);
                }
              }
            }
          }

          for (final dateDoc in chunk) {
            refsToDelete.add(dateDoc.reference);
          }
        }

        // The progress/{dateId} parents are never written, so the listing above
        // misses every entry; sweep them up by their groupId field.
        final entriesByGroup = await firestore
            .collectionGroup('entries')
            .where('groupId', isEqualTo: groupId)
            .get();
        final seenEntries = entryRefs.map((r) => r.path).toSet();
        for (final doc in entriesByGroup.docs) {
          if (seenEntries.add(doc.reference.path)) {
            entryRefs.add(doc.reference);
          }
          final dateId = doc.data()['dateId'];
          if (dateId is String && dateId.isNotEmpty) {
            progressDateIds.add(dateId);
          }
        }

        const itemChunkSize = 25;
        for (var i = 0; i < entryRefs.length; i += itemChunkSize) {
          final chunk = entryRefs.sublist(
            i,
            i + itemChunkSize > entryRefs.length
                ? entryRefs.length
                : i + itemChunkSize,
          );
          final itemSnapshots = await Future.wait(
            chunk.map((entryRef) async {
              try {
                return await entryRef.collection('items').get();
              } catch (e, st) {
                await _safeLog(e, st);
                return null;
              }
            }),
          );
          for (final snap in itemSnapshots) {
            if (snap != null) {
              refsToDelete.addAll(snap.docs.map((d) => d.reference));
            }
          }
        }
        refsToDelete.addAll(entryRefs);

        if (refsToDelete.isNotEmpty) {
          await _deleteInBatches(refsToDelete);
        }
      } catch (e, st) {
        failures.add('progress');
        await _safeLog(e, st);
      }

      // 3. read_log entries and the caller's own Amen likes. The date parents
      // are never written, and rules do not allow listing them or other
      // members' entries, so probe dates we can enumerate from the schedule,
      // progress, and the caller's own entries, plus today.
      try {
        final readLogDates = <String>{...progressDateIds};
        final now = DateTime.now();
        readLogDates.add(
          '${now.year}-${now.month.toString().padLeft(2, '0')}-'
          '${now.day.toString().padLeft(2, '0')}',
        );
        try {
          final scheduleSnap =
              await groupRef.collection(GroupCollections.schedule).get();
          for (final doc in scheduleSnap.docs) {
            readLogDates.add(doc.id);
          }
        } catch (e, st) {
          await _safeLog(e, st);
        }
        try {
          final ownEntries = await firestore
              .collectionGroup('entries')
              .where('uid', isEqualTo: ownerUid)
              .get();
          for (final doc in ownEntries.docs) {
            final segments = doc.reference.path.split('/');
            if (segments.length >= 6 &&
                segments[1] == groupId &&
                segments[2] == 'read_log') {
              readLogDates.add(segments[3]);
            }
          }
        } catch (e, st) {
          await _safeLog(e, st);
        }

        final readLogEntryRefs = <DocumentReference>[];
        try {
          final groupedEntries = await firestore
              .collectionGroup('entries')
              .where('groupId', isEqualTo: groupId)
              .get();
          for (final doc in groupedEntries.docs) {
            final segments = doc.reference.path.split('/');
            if (segments.length >= 6 &&
                segments[1] == groupId &&
                segments[2] == 'read_log') {
              readLogEntryRefs.add(doc.reference);
            }
          }
        } catch (e, st) {
          await _safeLog(e, st);
        }

        final dates = readLogDates.where((d) => d.isNotEmpty).toList();
        const dateChunkSize = 25;
        for (var i = 0; i < dates.length; i += dateChunkSize) {
          final chunk = dates.sublist(
            i,
            i + dateChunkSize > dates.length ? dates.length : i + dateChunkSize,
          );
          final entriesSnapshots = await Future.wait(
            chunk.map((date) async {
              try {
                return await groupRef
                    .collection('read_log')
                    .doc(date)
                    .collection('entries')
                    .get();
              } catch (e, st) {
                await _safeLog(e, st);
                return null;
              }
            }),
          );
          for (final snap in entriesSnapshots) {
            if (snap != null) {
              readLogEntryRefs.addAll(snap.docs.map((d) => d.reference));
            }
          }
        }

        final seenReadLogEntries = <String>{};
        final uniqueReadLogEntries = <DocumentReference>[];
        for (final entryRef in readLogEntryRefs) {
          if (seenReadLogEntries.add(entryRef.path)) {
            uniqueReadLogEntries.add(entryRef);
          }
        }

        final readLogRefs = <DocumentReference>[];
        for (var i = 0; i < uniqueReadLogEntries.length; i += dateChunkSize) {
          final chunk = uniqueReadLogEntries.sublist(
            i,
            i + dateChunkSize > uniqueReadLogEntries.length
                ? uniqueReadLogEntries.length
                : i + dateChunkSize,
          );
          final likeSnapshots = await Future.wait(
            chunk.map((entryRef) async {
              try {
                return await entryRef.collection('likes').get();
              } catch (e, st) {
                await _safeLog(e, st);
                return null;
              }
            }),
          );
          for (final likeSnap in likeSnapshots) {
            if (likeSnap == null) continue;
            for (final likeDoc in likeSnap.docs) {
              // Rules allow only the liker to delete their own Amen.
              if (likeDoc.id == ownerUid) {
                readLogRefs.add(likeDoc.reference);
              }
            }
          }
        }
        readLogRefs.addAll(uniqueReadLogEntries);

        if (readLogRefs.isNotEmpty) {
          await _deleteInBatches(readLogRefs);
        }
      } catch (e, st) {
        failures.add('read_log');
        await _safeLog(e, st);
      }

      // 4. Schedule, Join Requests, Invitations
      final baseCollections = [
        GroupCollections.schedule,
        GroupCollections.joinRequests,
        GroupCollections.invites,
      ];

      await Future.wait(
        baseCollections.map((coll) async {
          try {
            final snap = await groupRef.collection(coll).get();
            if (snap.docs.isNotEmpty) {
              await _deleteInBatches(
                  snap.docs.map((d) => d.reference).toList());
            }
          } catch (e, st) {
            failures.add(coll);
            await _safeLog(e, st);
          }
        }),
      );

      // 5. progressSummary documents and their entries
      try {
        final refsToDelete = <DocumentReference>[];
        final summarySnap = await groupRef.collection('progressSummary').get();
        for (final summaryDoc in summarySnap.docs) {
          final entriesSnap =
              await summaryDoc.reference.collection('entries').get();
          for (final entryDoc in entriesSnap.docs) {
            refsToDelete.add(entryDoc.reference);
          }
          refsToDelete.add(summaryDoc.reference);
        }
        if (refsToDelete.isNotEmpty) {
          await _deleteInBatches(refsToDelete);
        }
      } catch (e, st) {
        failures.add('progressSummary');
        await _safeLog(e, st);
      }

      // 6. Members last: join-code and Amen cleanup rules require the caller's
      // membership document to still exist above.
      try {
        final membersSnap =
            await groupRef.collection(GroupCollections.members).get();
        if (membersSnap.docs.isNotEmpty) {
          await _deleteInBatches(
              membersSnap.docs.map((d) => d.reference).toList());
        }
      } catch (e, st) {
        failures.add(GroupCollections.members);
        await _safeLog(e, st);
      }

      // Finally delete the group document only if no critical sub-collections failed to clear.
      // We allow some flexibility but prefer a clean state.
      if (failures.isEmpty) {
        await groupRef.delete();
      } else {
        throw StateError(
          'Failed to clean up all sub-collections: ${failures.join(', ')}. Group document preserved.',
        );
      }
    } catch (e, st) {
      await _safeLog(e, st);
      rethrow;
    }
  }

  Future<void> _deleteInBatches(List<DocumentReference> refs) async {
    const batchSize = 500;
    for (var i = 0; i < refs.length; i += batchSize) {
      final batch = firestore.batch();
      final end = (i + batchSize < refs.length) ? i + batchSize : refs.length;
      for (var j = i; j < end; j++) {
        batch.delete(refs[j]);
      }
      await batch.commit();
    }
  }

  /// Recalculate and persist the overall completed chapter count for [uid]
  /// within [groupId] by summing per-day entry item counts. Also backfills the
  /// per-day 'count' field when missing.
  Future<void> recalcProgressForUserInGroup({
    required String groupId,
    required String uid,
  }) async {
    try {
      final groupRef =
          firestore.collection(GroupCollections.groups).doc(groupId);
      final groupSnap = await groupRef.get();
      if (!groupSnap.exists) return;
      final ownerUid = groupSnap.data()?['ownerUid'] as String?;
      final isOwner = ownerUid == uid;

      // Ensure user is a member or owner before proceeding.
      final memberSnap =
          await groupRef.collection(GroupCollections.members).doc(uid).get();
      if (!memberSnap.exists && !isOwner) return;

      // ⚡ Bolt: Use a hybrid approach. First, try fetching all entries using a single
      // collectionGroup query. This relies on 'groupId' being present.
      final entriesSnap = await firestore
          .collectionGroup('entries')
          .where('uid', isEqualTo: uid)
          .where('groupId', isEqualTo: groupId)
          .get();

      final foundEntryRefs = entriesSnap.docs.map((d) => d.reference).toSet();
      final allDateSnaps = await groupRef.collection('progress').get();

      // For any date that wasn't found by the collectionGroup query, we must fetch
      // it individually to handle legacy data (missing groupId) and ensure correctness.
      final missingDates = allDateSnaps.docs.where((dateDoc) {
        final entryRef = dateDoc.reference.collection('entries').doc(uid);
        return !foundEntryRefs.contains(entryRef);
      }).toList();

      final fallbackSnaps = <DocumentSnapshot<Map<String, dynamic>>>[];
      if (missingDates.isNotEmpty) {
        // Fetch missing entries in parallel chunks.
        const chunkSize = 30;
        for (var i = 0; i < missingDates.length; i += chunkSize) {
          final chunk = missingDates.sublist(
            i,
            i + chunkSize > missingDates.length
                ? missingDates.length
                : i + chunkSize,
          );
          final futures = chunk.map(
            (d) => d.reference.collection('entries').doc(uid).get(),
          );
          fallbackSnaps.addAll(await Future.wait(futures));
        }
      }

      int total = 0;
      final repairFutures = <Future<int>>[];

      final allRelevantSnaps = [
        ...entriesSnap.docs,
        ...fallbackSnaps.where((s) => s.exists),
      ];

      for (final entrySnap in allRelevantSnaps) {
        final entryRef = entrySnap.reference;
        final data = entrySnap.data();

        final count = (data?['count'] as num?)?.toInt();

        // Backfill groupId if missing — but only when count is present, since the
        // count-repair branch below already writes groupId in the same set().
        if (data != null && !data.containsKey('groupId') && count != null) {
          unawaited(
            entryRef.set({
              'groupId': groupId,
              'uid': uid,
              'dateId': entryRef.parent.parent?.id,
            }, SetOptions(merge: true)),
          );
        }

        if (count != null) {
          total += count;
        } else {
          // If 'count' is missing, calculate it from 'items' subcollection.
          // We do this in parallel for all missing entries.
          repairFutures.add(() async {
            try {
              final itemsSnap = await entryRef.collection('items').get();
              final c = itemsSnap.docs.length;
              try {
                await entryRef.set({
                  'count': c,
                  'uid': uid,
                  'groupId': groupId,
                  'dateId': entryRef.parent.parent?.id,
                }, SetOptions(merge: true));
              } catch (_) {}
              return c;
            } catch (e, st) {
              await _safeLog(e, st);
              return 0;
            }
          }());
        }
      }

      if (repairFutures.isNotEmpty) {
        final repairedCounts = await Future.wait(repairFutures);
        total += repairedCounts.fold(0, (acc, c) => acc + c);
      }

      final summaryRef = groupRef
          .collection('progressSummary')
          .doc('data')
          .collection('entries')
          .doc(uid);
      await summaryRef.set({
        'completed': total,
        'uid': uid,
      }, SetOptions(merge: true));
    } catch (e, st) {
      await _safeLog(e, st);
    }
  }

  Future<List<Group>> _fetchGroupsByIds(List<String> ids) async {
    if (ids.isEmpty) return [];
    final uniqueIds = ids.toSet().toList();
    final futures = <Future<QuerySnapshot<Map<String, dynamic>>>>[];

    for (var i = 0; i < uniqueIds.length; i += 30) {
      final end = i + 30 > uniqueIds.length ? uniqueIds.length : i + 30;
      final batch = uniqueIds.sublist(i, end);
      futures.add(
        firestore
            .collection(GroupCollections.groups)
            .where(FieldPath.documentId, whereIn: batch)
            .get(),
      );
    }

    final results = await Future.wait(futures);
    // Soft-deleted groups (#776) never leak into any live list, and an
    // owner-archived group is shelved: neither returns through a live fetch.
    return results
        .expand((snap) => snap.docs)
        .map(Group.fromFirestore)
        .where((g) => g.deletedAt == null && !g.isArchived)
        .toList();
  }

  /// Recalculate progress summaries for all groups the user belongs to or owns.
  Future<void> fixMemberProgressSummariesForUser(String uid) async {
    try {
      final groups = <String, Group>{};

      // 1. Groups where user is a member
      final memberSnaps = await firestore
          .collectionGroup(GroupCollections.members)
          .where('uid', isEqualTo: uid)
          .get();

      final memberGroupIds = memberSnaps.docs
          .map((doc) => doc.reference.parent.parent?.id)
          .whereType<String>()
          .toList();

      final memberGroups = await _fetchGroupsByIds(memberGroupIds);
      for (final g in memberGroups) {
        groups[g.id] = g;
      }

      // 2. Groups owned by user
      final ownerSnaps = await firestore
          .collection(GroupCollections.groups)
          .where('ownerUid', isEqualTo: uid)
          .get();
      for (final doc in ownerSnaps.docs) {
        final g = Group.fromFirestore(doc);
        groups[g.id] = g;
      }

      await Future.wait(
        groups.values.map(
          (g) => recalcProgressForUserInGroup(groupId: g.id, uid: uid),
        ),
      );
    } catch (e, st) {
      await _safeLog(e, st);
    }
  }

  /// Toggles the read status for a specific user on a specific date in a group.
  ///
  /// If [schedule.chapters] is not empty, it updates the 'count' and 'items'
  /// sub-collection. If [schedule.chapters] is empty, it toggles the 'done' flag.
  Future<bool> toggleReadStatus({
    required String groupId,
    required String uid,
    required GroupSchedule schedule,
    required bool read,
    Set<int>? currentlyChecked,
  }) async {
    try {
      final dateKey = dateId(schedule.date);
      final db = firestore;
      final entryRef = db
          .collection(GroupCollections.groups)
          .doc(groupId)
          .collection('progress')
          .doc(dateKey)
          .collection('entries')
          .doc(uid);
      final summaryRef = db
          .collection(GroupCollections.groups)
          .doc(groupId)
          .collection('progressSummary')
          .doc('data')
          .collection('entries')
          .doc(uid);

      if (schedule.chapters.isEmpty) {
        if (read) {
          await entryRef.set({
            'done': true,
            'ts': FieldValue.serverTimestamp(),
            'uid': uid,
            'groupId': groupId,
            'dateId': dateKey,
          }, SetOptions(merge: true));
        } else {
          await entryRef.delete();
        }
        return true;
      }

      final snapshots =
          await Future.wait<DocumentSnapshot<Map<String, dynamic>>>([
        entryRef.get(),
        summaryRef.get(),
      ]);
      final entrySnap = snapshots[0];
      final summarySnap = snapshots[1];
      final nowTs = FieldValue.serverTimestamp();
      final currentCount = (entrySnap.data()?['count'] as num?)?.toInt() ??
          (currentlyChecked?.length ?? 0);
      final desiredCount = read ? schedule.chapters.length : 0;
      final delta = desiredCount - currentCount;
      final itemsCollection = entryRef.collection('items');
      final prevCompleted =
          (summarySnap.data()?['completed'] as num?)?.toInt() ?? 0;

      final batch = db.batch();
      if (read) {
        for (var i = 0; i < schedule.chapters.length; i++) {
          if (currentlyChecked?.contains(i) ?? false) continue;
          batch.set(itemsCollection.doc(i.toString()), {
            'done': true,
            'ts': nowTs,
          });
        }
        batch.set(
            entryRef,
            {
              'done': true,
              'ts': nowTs,
              'uid': uid,
              'groupId': groupId,
              'dateId': dateKey,
              'count': desiredCount,
            },
            SetOptions(merge: true));
      } else {
        if (currentlyChecked != null && currentlyChecked.isNotEmpty) {
          for (final idx in currentlyChecked) {
            batch.delete(itemsCollection.doc(idx.toString()));
          }
        } else {
          // If we don't know what's checked, delete all possible indexes
          for (var i = 0; i < schedule.chapters.length; i++) {
            batch.delete(itemsCollection.doc(i.toString()));
          }
        }

        if (entrySnap.exists) {
          if (desiredCount == 0) {
            batch.delete(entryRef);
          } else {
            batch.update(entryRef, {'count': desiredCount, 'ts': nowTs});
          }
        }
      }

      if (delta != 0) {
        final updatedCompleted = prevCompleted + delta;
        batch.set(
            summaryRef,
            {
              'completed': updatedCompleted < 0 ? 0 : updatedCompleted,
              'uid': uid,
            },
            SetOptions(merge: true));
      }
      await batch.commit();

      if (read) {
        // Marking read credits the whole day; un-marking never takes a lap
        // back, matching how the reading-to-habit coupling only ever flows one
        // way. Best-effort: the reading itself is already recorded.
        await readThroughCoordinator.creditGroupReading(
          uid: uid,
          schedule: schedule,
          checkedIndices:
              List<int>.generate(schedule.chapters.length, (i) => i),
        );
      }
      return true;
    } catch (e, st) {
      await _safeLog(e, st);
      return false;
    }
  }

  /// Offline-safe alias for [toggleReadStatus].
  Future<bool> updateDailyReading({
    required String groupId,
    required String uid,
    required GroupSchedule schedule,
    required bool read,
    Set<int>? currentlyChecked,
  }) =>
      toggleReadStatus(
        groupId: groupId,
        uid: uid,
        schedule: schedule,
        read: read,
        currentlyChecked: currentlyChecked,
      );

  /// Stream of completion counts/status for each day in the schedule for a specific user.
  ///
  /// Returns a map where key is dateId and value is the count of chapters read.
  Stream<Map<String, int>> userProgressForGroup(String groupId, String uid) {
    return firestore
        .collectionGroup('entries')
        .where('groupId', isEqualTo: groupId)
        .where('uid', isEqualTo: uid)
        .snapshots()
        .map((snap) {
      final progress = <String, int>{};
      for (final doc in snap.docs) {
        final data = doc.data();
        final dateId = data['dateId'] as String?;
        final count = (data['count'] as num?)?.toInt() ?? 0;
        final done = data['done'] as bool? ?? false;
        if (dateId != null) {
          progress[dateId] = count > 0 ? count : (done ? 1 : 0);
        }
      }
      return progress;
    });
  }

  /// Rewrites [uid]'s own progress in-place so each tick lands on the new
  /// day that holds the same chapter, using the pure [remapProgress].
  ///
  /// Rules allow `progress/{dateId}/entries/{uid}` writes only from the same
  /// uid, so this method repairs only the caller's own progress. Cross-member
  /// repair is the Cloud Function's job (Phase 5b).
  Future<void> applyOwnRemap({
    required String groupId,
    required String uid,
    required List<GroupSchedule> oldDays,
    required List<GroupSchedule> newDays,
  }) async {
    try {
      final entriesSnap = await firestore
          .collection(GroupCollections.groups)
          .doc(groupId)
          .collection('progress')
          .get();

      final completedByDate = <String, Set<int>>{};
      for (final dayDoc in entriesSnap.docs) {
        final dateId = dayDoc.id;
        final entryRef = dayDoc.reference.collection('entries').doc(uid);
        final entrySnap = await entryRef.get();
        if (!entrySnap.exists) continue;
        final data = entrySnap.data() ?? <String, dynamic>{};
        final count = (data['count'] as num?)?.toInt() ?? 0;
        if (count > 0) {
          final itemsSnap = await entryRef.collection('items').get();
          completedByDate[dateId] = {
            for (final item in itemsSnap.docs) int.parse(item.id),
          };
        } else if (data['done'] == true) {
          // Legacy "whole day done" — empty set means every chapter.
          completedByDate[dateId] = <int>{};
        }
      }

      final remap = remapProgress(
        oldDays: oldDays,
        newDays: newDays,
        completedByDate: {uid: completedByDate},
      );

      final moved = remap.byDate[uid] ?? const <String, Set<int>>{};

      final groupRef =
          firestore.collection(GroupCollections.groups).doc(groupId);

      // Collect delete and set ops; commit in chunks so a long plan stays
      // under Firestore's 500-write batch cap.
      final ops = <_Op>[];
      for (final dayDoc in entriesSnap.docs) {
        final entryRef = dayDoc.reference.collection('entries').doc(uid);
        final items = await entryRef.collection('items').get();
        for (final item in items.docs) {
          ops.add(_Op.delete(item.reference));
        }
        ops.add(_Op.delete(entryRef));
      }

      moved.forEach((dateId, indices) {
        if (indices.isEmpty) return;
        final entryRef = groupRef
            .collection('progress')
            .doc(dateId)
            .collection('entries')
            .doc(uid);
        for (final idx in indices) {
          ops.add(_Op.set(
            entryRef.collection('items').doc(idx.toString()),
            <String, dynamic>{'done': true},
          ));
        }
        ops.add(_Op.set(entryRef, <String, dynamic>{
          'done': true,
          'uid': uid,
          'groupId': groupId,
          'dateId': dateId,
          'count': indices.length,
        }));
      });

      // Repair the cached total absolutely — fixes the pre-existing drift.
      final summaryRef = groupRef
          .collection('progressSummary')
          .doc('data')
          .collection('entries')
          .doc(uid);
      final newTotalCount =
          moved.values.fold<int>(0, (total, s) => total + s.length);
      ops.add(_Op.set(summaryRef, <String, dynamic>{
        'completed': newTotalCount,
        'uid': uid,
      }));

      for (var i = 0; i < ops.length; i += _writeBatchSize) {
        // ignore: avoid_print
        for (var k = i;
            k <
                (i + _writeBatchSize < ops.length
                    ? i + _writeBatchSize
                    : ops.length);
            k++) {
          // ignore: avoid_print
        }
        final batch = firestore.batch();
        final end = (i + _writeBatchSize < ops.length)
            ? i + _writeBatchSize
            : ops.length;
        for (var j = i; j < end; j++) {
          ops[j].apply(batch);
        }
        await batch.commit();
      }
    } catch (e, st) {
      await _safeLog(e, st);
    }
  }

  /// Stamps `members/{uid}.remappedRevision` so the next open can skip the
  /// repair when the plan has not changed since this uid last ran it.
  Future<void> markMemberRemapped({
    required String groupId,
    required String uid,
    required int revision,
  }) async {
    try {
      await firestore
          .collection(GroupCollections.groups)
          .doc(groupId)
          .collection(GroupCollections.members)
          .doc(uid)
          .set({'remappedRevision': revision}, SetOptions(merge: true));
    } catch (e, st) {
      await _safeLog(e, st);
    }
  }

  /// Whether [uid] still owes a self-repair for [groupId]. True when the
  /// member's `remappedRevision` is behind the group's `planConfig.revision`,
  /// or the member has never run a remap.
  Future<bool> needsRemap({
    required String groupId,
    required String uid,
  }) async {
    final groupSnap =
        await firestore.collection(GroupCollections.groups).doc(groupId).get();
    if (!groupSnap.exists) return false;
    final planConfig = groupSnap.data()?['planConfig'];
    final revision = (planConfig is Map)
        ? ((planConfig['revision'] as num?)?.toInt() ?? 0)
        : 0;
    final memberSnap = await firestore
        .collection(GroupCollections.groups)
        .doc(groupId)
        .collection(GroupCollections.members)
        .doc(uid)
        .get();
    if (!memberSnap.exists) return false;
    final memberRevision =
        (memberSnap.data()?['remappedRevision'] as num?)?.toInt() ?? 0;
    return memberRevision < revision;
  }

  /// Calls `remapGroupProgress` so the Cloud Function can repair everyone's
  /// progress cross-member. Returns true on success, false on any failure —
  /// the caller falls back to [applyOwnRemap] for the local user's ticks.
  Future<bool> remapGroupProgressCallable({
    required String groupId,
    required List<GroupSchedule> newDays,
  }) async {
    try {
      final callable = FirebaseFunctions.instanceFor(region: 'us-central1')
          .httpsCallable('remapGroupProgress');
      await AppCheckService.instance.guard(
        () => callable.call({
          'groupId': groupId,
          'days': [
            for (final day in newDays)
              {
                'dateId': dateId(day.date),
                'chapters': day.chapters,
              },
          ],
        }),
      );
      return true;
    } catch (e, st) {
      await _safeLog(e, st);
      return false;
    }
  }
}

class _Op {
  final DocumentReference ref;
  final Map<String, dynamic>? payload; // null => delete
  const _Op._(this.ref, this.payload);
  factory _Op.delete(DocumentReference r) => _Op._(r, null);
  factory _Op.set(DocumentReference r, Map<String, dynamic> data) =>
      _Op._(r, data);
  void apply(WriteBatch batch) {
    if (payload == null) {
      batch.delete(ref);
    } else {
      batch.set(ref, payload);
    }
  }
}

class _UserInfo {
  final String name;
  final String? photoUrl;
  _UserInfo(this.name, this.photoUrl);
}
