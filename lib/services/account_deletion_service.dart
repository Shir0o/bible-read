import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'error_logger.dart';
import 'group_service.dart';
import 'reminder_service.dart';

class _CollectionSpec {
  final String name;
  final List<_CollectionSpec> children;

  const _CollectionSpec(this.name, [this.children = const []]);
}

/// Permanently removes a reader's server-side and on-device personal data.
///
/// The Firestore client cannot issue a recursive delete, so the complete tree
/// of personal subcollections is enumerated here. A server-side Auth `onDelete`
/// trigger provides a second cleanup pass for anything missed.
class AccountDeletionService {
  static const String pendingFirestoreCacheClearKey =
      'privacy.clearFirestorePersistenceOnNextLaunch';

  static const List<_CollectionSpec> _userTree = [
    _CollectionSpec('private'),
    _CollectionSpec('friendships'),
    _CollectionSpec('friend_feed', [
      _CollectionSpec('entries', [_CollectionSpec('likes')]),
    ]),
    _CollectionSpec('friend_badge_log', [_CollectionSpec('likes')]),
    _CollectionSpec('seasonChallenges'),
    _CollectionSpec('seasonRewards'),
    _CollectionSpec('reading', [_CollectionSpec('likes')]),
    _CollectionSpec('app_opens'),
    _CollectionSpec('reflections'),
    _CollectionSpec('nudges'),
    _CollectionSpec('notificationPrefs'),
    _CollectionSpec('settings'),
    _CollectionSpec('notifications'),
    _CollectionSpec('plan_progress'),
    _CollectionSpec('plan_pace'),
    _CollectionSpec('bible_books'),
    _CollectionSpec('read_throughs'),
    _CollectionSpec('read_through_state'),
    _CollectionSpec('achievements'),
    _CollectionSpec('summary'),
    _CollectionSpec('cache'),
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

  /// Deletes all server-side Firestore data owned by [uid]. Handles Groups
  /// owned by the user (deletes empty Groups, otherwise transfers ownership),
  /// removes memberships, authored Group/Feed entries, custom plans, and the
  /// entire `users/{uid}` document tree.
  Future<void> deleteUserData(String uid) async {
    if (uid.isEmpty) return;

    try {
      await _deleteGroupMemberships(uid);
    } catch (e, st) {
      ErrorLogger.log(e, st);
    }

    try {
      await _deleteAuthoredEntries(uid);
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

    try {
      final refs = <DocumentReference>[];
      final userRef = firestore.collection('users').doc(uid);
      for (final spec in _userTree) {
        await _collectTree(
          userRef.collection(spec.name),
          spec.children,
          refs,
        );
      }
      await _deleteRefs(refs);
      await userRef.delete();
    } catch (e, st) {
      ErrorLogger.log(e, st);
    }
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

        final batch = firestore.batch();
        batch.delete(membership.reference);
        batch.update(groupRef, {'memberCount': FieldValue.increment(-1)});
        await batch.commit();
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
      for (final child in const ['likes', 'items']) {
        try {
          final childSnap = await entry.reference.collection(child).get();
          refs.addAll(childSnap.docs.map((d) => d.reference));
        } catch (_) {
          // Not every entry type has likes or items.
        }
      }
      refs.add(entry.reference);
    }
    await _deleteRefs(refs);
  }

  Future<void> _collectTree(
    CollectionReference<Map<String, dynamic>> collection,
    List<_CollectionSpec> specs,
    List<DocumentReference> out,
  ) async {
    final snap = await collection.get();
    for (final doc in snap.docs) {
      for (final spec in specs) {
        await _collectTree(
          doc.reference.collection(spec.name),
          spec.children,
          out,
        );
      }
      out.add(doc.reference);
    }
  }

  Future<void> _deleteRefs(List<DocumentReference> refs) async {
    const chunkSize = 400;
    for (var i = 0; i < refs.length; i += chunkSize) {
      final end = (i + chunkSize > refs.length) ? refs.length : i + chunkSize;
      final batch = firestore.batch();
      for (var j = i; j < end; j++) {
        batch.delete(refs[j]);
      }
      await batch.commit();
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
