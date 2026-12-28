import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'error_logger.dart';
import 'group_service.dart';
import 'reminder_service.dart';

/// Permanently removes a reader's server-side and on-device personal data.
///
/// This is a first pass: it removes what the security rules let the reader
/// delete. The server-side Auth `onDelete` trigger (`cleanupDeletedUser`) then
/// removes the rest, such as server-only documents and Amens other readers left
/// on this reader's entries.
class AccountDeletionService {
  static const String pendingFirestoreCacheClearKey =
      'privacy.clearFirestorePersistenceOnNextLaunch';

  /// The subcollections of `users/{uid}` a reader may list and delete. One
  /// denied delete fails its whole batch, so server-only subcollections
  /// (friendships, achievements, seasonRewards, ...) must stay out of this list.
  static const List<String> _userCollections = [
    'reading',
    'app_opens',
    'reflections',
    'nudges',
    'notificationPrefs',
    'settings',
    'notifications',
    'plan_progress',
    'plan_pace',
    'bible_books',
    'read_throughs',
    'read_through_state',
    'summary',
    'cache',
  ];

  final FirebaseFirestore firestore;

  AccountDeletionService({FirebaseFirestore? firestore})
      : firestore = firestore ?? FirebaseFirestore.instance;

  /// Clears the persisted Firestore cache once, during startup, before any
  /// Firestore query runs. Safe to call on every launch.
  static Future<void> clearPendingPersistenceIfNeeded(
    FirebaseFirestore firestore,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    if (!(prefs.getBool(pendingFirestoreCacheClearKey) ?? false)) return;
    try {
      await firestore.clearPersistence();
      await prefs.setBool(pendingFirestoreCacheClearKey, false);
    } catch (e, st) {
      ErrorLogger.log(e, st);
    }
  }

  /// Deletes the Firestore data [uid] may delete. Handles Groups owned by the
  /// user (deletes empty Groups, otherwise transfers ownership), removes
  /// memberships, authored Group/Feed entries, custom plans, and the
  /// `users/{uid}` profile with its personal subcollections.
  Future<void> deleteUserData(String uid) async {
    if (uid.isEmpty) return;

    // Before the memberships: only a member may read what sits under an entry.
    try {
      await _deleteAuthoredEntries(uid);
    } catch (e, st) {
      ErrorLogger.log(e, st);
    }

    try {
      await _deleteGroupMemberships(uid);
    } catch (e, st) {
      ErrorLogger.log(e, st);
    }

    // Likes/Amen the departing reader left on other people's entries.
    try {
      final likes = await firestore
          .collectionGroup('likes')
          .where('uid', isEqualTo: uid)
          .get();
      await _deleteRefs(likes.docs.map((d) => d.reference).toList());
    } catch (e, st) {
      ErrorLogger.log(e, st);
    }

    try {
      final joinRequests = await firestore
          .collectionGroup('joinRequests')
          .where('uid', isEqualTo: uid)
          .get();
      await _deleteRefs(joinRequests.docs.map((d) => d.reference).toList());
    } catch (e, st) {
      ErrorLogger.log(e, st);
    }

    try {
      final plans = await firestore
          .collection('custom_plans')
          .where('userId', isEqualTo: uid)
          .get();
      await _deleteRefs(plans.docs.map((d) => d.reference).toList());
    } catch (e, st) {
      ErrorLogger.log(e, st);
    }

    final userRef = firestore.collection('users').doc(uid);
    // The rules allow this one document, not a listing of `private`.
    await _deleteRefs([userRef.collection('private').doc('profile')]);
    for (final name in _userCollections) {
      try {
        final snap = await userRef.collection(name).get();
        await _deleteRefs(snap.docs.map((d) => d.reference).toList());
      } catch (e, st) {
        ErrorLogger.log(e, st);
      }
    }
    await _deleteRefs([userRef]);
  }

  Future<void> _deleteGroupMemberships(String uid) async {
    final memberships = await firestore
        .collectionGroup('members')
        .where('uid', isEqualTo: uid)
        .get();

    for (final membership in memberships.docs) {
      final groupRef = membership.reference.parent.parent;
      if (groupRef == null) continue;
      try {
        final groupSnap = await groupRef.get();
        final isOwner = groupSnap.data()?['ownerUid'] == uid;

        if (isOwner) {
          final members = await groupRef.collection('members').get();
          final others = members.docs
              .where((d) => d.id != uid && (d.data()['uid'] ?? d.id) != uid)
              .toList();

          if (others.isEmpty) {
            await GroupService(firestore: firestore).deleteGroup(
              groupId: groupRef.id,
              ownerUid: uid,
            );
            continue;
          }

          final newOwner = _pickNewOwner(others);
          final batch = firestore.batch();
          batch.update(groupRef, {
            'ownerUid': newOwner.id,
            'memberCount': FieldValue.increment(-1),
          });
          batch.update(newOwner.reference, {'role': 'owner'});
          batch.delete(membership.reference);
          await batch.commit();
          continue;
        }

        // A plain member may not write memberCount; the server corrects it.
        await membership.reference.delete();
      } catch (e, st) {
        ErrorLogger.log(e, st);
        try {
          await membership.reference.delete();
        } catch (e, st) {
          ErrorLogger.log(e, st);
        }
      }
    }
  }

  QueryDocumentSnapshot<Map<String, dynamic>> _pickNewOwner(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> others,
  ) {
    for (final member in others) {
      if (member.data()['role'] == 'admin') return member;
    }
    return others.first;
  }

  Future<void> _deleteAuthoredEntries(String uid) async {
    final entries = await firestore
        .collectionGroup('entries')
        .where('uid', isEqualTo: uid)
        .get();
    final refs = <DocumentReference>[];
    for (final entry in entries.docs) {
      final path = entry.reference.path;
      if (path.contains('/progressSummary/')) {
        refs.add(entry.reference);
        continue;
      }
      try {
        final children = await entry.reference
            .collection(path.contains('/progress/') ? 'items' : 'likes')
            .get();
        // Only the server may delete other readers' Amens. Deleting the entry
        // above them would hide them from it, so it gets the whole entry.
        if (!path.contains('/progress/') &&
            children.docs.any((d) => d.id != uid)) {
          continue;
        }
        refs.addAll(children.docs.map((d) => d.reference));
        refs.add(entry.reference);
      } catch (_) {
        // Unreadable, e.g. in a Group the reader left: also the server's.
      }
    }
    await _deleteRefs(refs);
  }

  Future<void> _deleteRefs(List<DocumentReference> refs) async {
    const chunkSize = 400;
    for (var i = 0; i < refs.length; i += chunkSize) {
      final end = (i + chunkSize > refs.length) ? refs.length : i + chunkSize;
      final batch = firestore.batch();
      for (var j = i; j < end; j++) {
        batch.delete(refs[j]);
      }
      try {
        await batch.commit();
      } catch (e, st) {
        ErrorLogger.log(e, st);
      }
    }
  }

  /// Clears the persisted offline Firestore cache immediately when possible,
  /// otherwise schedules it for the next startup before any query runs.
  /// Used on sign-out as well as account deletion.
  Future<void> clearOfflineCache() async {
    final prefs = await SharedPreferences.getInstance();
    var cleared = false;
    try {
      await firestore.clearPersistence();
      cleared = true;
    } catch (e, st) {
      ErrorLogger.log(e, st);
    }
    if (cleared) {
      await prefs.remove(pendingFirestoreCacheClearKey);
    } else {
      await prefs.setBool(pendingFirestoreCacheClearKey, true);
    }
  }

  /// Clears local preferences, cancels the daily reminder, and schedules
  /// clearing the offline Firestore cache. If the cache cannot be cleared
  /// immediately (the Firestore instance is already running), the persisted
  /// flag ensures it is cleared on the next launch before any query.
  Future<void> clearLocalState() async {
    try {
      await ReminderService().cancelReminder();
    } catch (e, st) {
      ErrorLogger.log(e, st);
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    await clearOfflineCache();
  }
}
