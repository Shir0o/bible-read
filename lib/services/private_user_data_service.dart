import 'package:cloud_firestore/cloud_firestore.dart';

/// Stores sensitive, owner-only account metadata outside the publicly readable
/// `users/{uid}` profile document.
///
/// Email and FCM tokens live in `users/{uid}/private/profile`. Older app
/// versions wrote them onto the root user document; [migrateLegacyFields] moves
/// those values into the private record and removes them from the root.
class PrivateUserDataService {
  static const String privateCollection = 'private';
  static const String profileDocId = 'profile';

  final FirebaseFirestore firestore;

  PrivateUserDataService({FirebaseFirestore? firestore})
      : firestore = firestore ?? FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> _profileRef(String uid) => firestore
      .collection('users')
      .doc(uid)
      .collection(privateCollection)
      .doc(profileDocId);

  Future<void> saveEmail(String uid, String? email) async {
    final normalized = email?.trim().toLowerCase();
    if (uid.isEmpty || normalized == null || normalized.isEmpty) return;
    final now = Timestamp.now();
    await _profileRef(uid).set({
      'email': normalized,
      'emailUpdatedAt': now,
      'updatedAt': now,
    }, SetOptions(merge: true));
  }

  Future<void> saveFcmToken(String uid, String token) async {
    if (uid.isEmpty || token.isEmpty) return;
    final now = Timestamp.now();
    await _profileRef(uid).set({
      'fcmToken': token,
      'fcmTokenUpdatedAt': now,
      'updatedAt': now,
    }, SetOptions(merge: true));
  }

  Future<void> saveTimeZone(String uid, String timeZone) async {
    final normalized = timeZone.trim();
    if (uid.isEmpty || normalized.isEmpty) return;
    final now = Timestamp.now();
    await _profileRef(uid).set({
      'timeZone': normalized,
      'timeZoneUpdatedAt': now,
      'updatedAt': now,
    }, SetOptions(merge: true));
  }

  /// Saves the app's language so push notifications can be sent in it.
  Future<void> saveLanguage(String uid, String languageCode) async {
    if (uid.isEmpty || languageCode.isEmpty) return;
    await _profileRef(uid).set({
      'language': languageCode,
      'updatedAt': Timestamp.now(),
    }, SetOptions(merge: true));
  }

  Future<void> clearFcmToken(String uid) async {
    if (uid.isEmpty) return;
    final now = Timestamp.now();
    await _profileRef(uid).set({
      'fcmToken': null,
      'fcmTokenUpdatedAt': now,
      'updatedAt': now,
    }, SetOptions(merge: true));
  }

  /// Moves legacy `email` / `fcmToken` fields from `users/{uid}` into the
  /// private profile and deletes them from the root profile.
  Future<void> migrateLegacyFields(String uid) async {
    if (uid.isEmpty) return;
    final userRef = firestore.collection('users').doc(uid);
    final userSnap = await userRef.get();
    final data = userSnap.data();
    if (data == null) return;

    final hasEmail = data.containsKey('email');
    final hasToken = data.containsKey('fcmToken');
    if (!hasEmail && !hasToken) return;

    final privateUpdates = <String, dynamic>{};
    final now = Timestamp.now();
    if (hasEmail && data['email'] is String) {
      final email = (data['email'] as String).trim().toLowerCase();
      if (email.isNotEmpty) {
        privateUpdates['email'] = email;
        privateUpdates['emailUpdatedAt'] = now;
      }
    }
    if (hasToken && data['fcmToken'] is String) {
      final token = data['fcmToken'] as String;
      if (token.isNotEmpty) {
        privateUpdates['fcmToken'] = token;
        privateUpdates['fcmTokenUpdatedAt'] = now;
      }
    }
    if (privateUpdates.isNotEmpty) {
      privateUpdates['updatedAt'] = now;
      await _profileRef(uid).set(privateUpdates, SetOptions(merge: true));
    }

    final rootDeletes = <String, dynamic>{
      if (hasEmail) 'email': FieldValue.delete(),
      if (hasToken) 'fcmToken': FieldValue.delete(),
    };
    if (rootDeletes.isNotEmpty) {
      await userRef.update(rootDeletes);
    }
  }
}
