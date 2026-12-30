import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/group.dart';
import 'group_service.dart';

/// The result of resolving a join code: the group it redeems to and whether
/// the viewer already belongs to it.
class JoinCodeMatch {
  /// The normalised code that was resolved.
  final String code;

  /// The group the code redeems to.
  final Group group;

  /// Whether the viewer is already a member of the group.
  final bool isMember;

  /// Creates a [JoinCodeMatch].
  const JoinCodeMatch({
    required this.code,
    required this.group,
    required this.isMember,
  });
}

/// Generates, shares and redeems per-group join codes.
///
/// A code is six characters drawn from an alphabet that excludes I, O, 0 and
/// 1, so a spoken or handwritten code is not misread. It is stored twice: as
/// `code` in the member-only `groups/{groupId}/private/code` document for
/// display, and as the document id of a `joinCodes/{code}` lookup carrying the
/// group id, which makes uniqueness a property of the write itself — two
/// groups can never claim the same code, and redemption is a point read rather
/// than a query. Older builds wrote the code on the group document; that
/// legacy field is moved here the first time a member opens Share code.
///
/// Holding a group's current code is enough to join it, private groups
/// included: joining sends the code and the security rules check it. A
/// regenerated code stops working.
class JoinCodeService {
  /// Firestore collection holding code → group lookups.
  static const String collection = 'joinCodes';

  /// Subcollection under a group holding its member-only active code.
  static const String privateCollection = 'private';
  static const String codeDocId = 'code';

  /// Length of a generated code.
  static const int codeLength = 6;

  /// Unambiguous alphabet for codes: I, O, 0 and 1 excluded.
  static const String alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  /// Attempts to find an unused code before giving up. The alphabet gives
  /// 32^6 (~1B) codes, so exhausting even a handful of attempts is
  /// implausible; the cap keeps a pathological generator from looping.
  static const int _maxAttempts = 8;

  /// Firestore instance used for database operations.
  final FirebaseFirestore firestore;

  final String Function() _generateCode;

  /// Creates a [JoinCodeService] using [FirebaseFirestore.instance] by
  /// default. [generateCode] overrides code generation for tests.
  JoinCodeService({
    FirebaseFirestore? firestore,
    String Function()? generateCode,
  })  : firestore = firestore ?? FirebaseFirestore.instance,
        _generateCode = generateCode ?? generate;

  /// Generates a random code from [alphabet].
  static String generate() {
    final rng = Random.secure();
    return List.generate(
      codeLength,
      (_) => alphabet[rng.nextInt(alphabet.length)],
    ).join();
  }

  /// Normalises raw user input: uppercase, strip whitespace and dashes.
  static String normalize(String raw) =>
      raw.toUpperCase().replaceAll(RegExp(r'[\s\-]'), '');

  /// The website's invite page. Links shared before it moved here point to a
  /// GitHub Pages copy (docs/f/), which has to stay up for them.
  static const String invitePage = 'https://biblereadapp.com/f/';

  /// URL to share with others for joining via this [code]. The code sits in
  /// the fragment so it never reaches the web host's or a CDN's request logs.
  static String shareLink(String code) => '$invitePage#c=$code';

  /// Opens the phone app, when it is installed, on joining with this [code].
  static Uri appLink(String code) => Uri.parse('bibleread://group#code=$code');

  static String? _validatedCode(String? raw) {
    if (raw == null) return null;
    final norm = normalize(raw);
    if (norm.length == codeLength && norm.split('').every(alphabet.contains)) {
      return norm;
    }
    return null;
  }

  static String? _codeFromParameters(Map<String, String> params) =>
      _validatedCode(params['c']) ?? _validatedCode(params['code']);

  /// Extracts a 6-character group code from [uri] if present. Reads the
  /// fragment first; legacy links that put the code in the query string are
  /// still accepted so already-shared invites keep working.
  static String? codeFromUri(Uri uri) {
    if (uri.fragment.isNotEmpty) {
      try {
        final fromFragment = _codeFromParameters(
          Uri.splitQueryString(uri.fragment),
        );
        if (fromFragment != null) return fromFragment;
      } on FormatException {
        // Ignore a malformed fragment and fall through to the query string.
      }
      final rawFragment = _validatedCode(uri.fragment);
      if (rawFragment != null) return rawFragment;
    }
    return _codeFromParameters(uri.queryParameters);
  }

  /// Extracts a 6-character group code from raw user input or pasted URL text.
  static String? codeFromText(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final uri = Uri.tryParse(trimmed);
    if (uri != null) {
      final fromUri = codeFromUri(uri);
      if (fromUri != null) return fromUri;
    }
    final urlMatch = RegExp(r'https?://\S+').firstMatch(trimmed);
    if (urlMatch != null) {
      final embeddedUri = Uri.tryParse(urlMatch.group(0)!);
      if (embeddedUri != null) {
        final fromEmbedded = codeFromUri(embeddedUri);
        if (fromEmbedded != null) return fromEmbedded;
      }
    }
    final norm = normalize(trimmed);
    if (norm.length == codeLength) return norm;
    return null;
  }

  static String? _codeFromDoc(
    DocumentSnapshot<Map<String, dynamic>> snap, [
    String field = 'code',
  ]) {
    final code = snap.data()?[field];
    if (code is! String || code.isEmpty) return null;
    return code;
  }

  DocumentReference<Map<String, dynamic>> _codeRef(String groupId) => firestore
      .collection(GroupCollections.groups)
      .doc(groupId)
      .collection(privateCollection)
      .doc(codeDocId);

  /// Reserves a fresh, unused code inside [tx] and returns it. The lookup
  /// document is staged in the same transaction, so a concurrent writer
  /// claiming the same code conflicts and retries.
  Future<String> _claimNewCode(
    Transaction tx,
    String groupId,
  ) async {
    for (var attempt = 0; attempt < _maxAttempts; attempt++) {
      final code = _generateCode();
      final codeRef = firestore.collection(collection).doc(code);
      if ((await tx.get(codeRef)).exists) continue;
      tx.set(codeRef, {'groupId': groupId});
      return code;
    }
    throw StateError('Could not generate a unique join code');
  }

  /// Returns the group's code, generating one if the group predates join
  /// codes. Safe to call repeatedly. A legacy `joinCode` on the group
  /// document is moved into the member-only private document.
  Future<String> ensureGroupCode(String groupId) async {
    final groupRef = firestore.collection(GroupCollections.groups).doc(groupId);
    final codeRef = _codeRef(groupId);
    final existing = _codeFromDoc(await codeRef.get());
    if (existing != null) return existing;
    return firestore.runTransaction<String>((tx) async {
      final privateSnap = await tx.get(codeRef);
      final current = _codeFromDoc(privateSnap);
      if (current != null) return current;

      final groupSnap = await tx.get(groupRef);
      final legacy = _codeFromDoc(groupSnap, 'joinCode');
      if (legacy != null) {
        final lookupRef = firestore.collection(collection).doc(legacy);
        final lookupSnap = await tx.get(lookupRef);
        if (!lookupSnap.exists) {
          tx.set(lookupRef, {'groupId': groupId});
        }
        tx.set(codeRef, {'code': legacy});
        if (groupSnap.data()?.containsKey('joinCode') ?? false) {
          tx.update(groupRef, {'joinCode': FieldValue.delete()});
        }
        return legacy;
      }

      final code = await _claimNewCode(tx, groupId);
      tx.set(codeRef, {'code': code});
      return code;
    });
  }

  /// Replaces the group's code. The previous code stops resolving; any stale
  /// lookup for the group is retired so a regenerated group has exactly one.
  Future<String> regenerate(String groupId) async {
    final groupRef = firestore.collection(GroupCollections.groups).doc(groupId);
    final codeRef = _codeRef(groupId);
    return firestore.runTransaction<String>((tx) async {
      final snap = await tx.get(groupRef);
      if (!snap.exists) {
        throw StateError('Group does not exist');
      }
      final privateSnap = await tx.get(codeRef);
      final oldCode =
          _codeFromDoc(privateSnap) ?? _codeFromDoc(snap, 'joinCode');
      final oldLookupRef = oldCode == null
          ? null
          : firestore.collection(collection).doc(oldCode);
      final oldLookupExists =
          oldLookupRef != null && (await tx.get(oldLookupRef)).exists;
      final code = await _claimNewCode(tx, groupId);
      tx.set(codeRef, {'code': code});
      if (snap.data()?.containsKey('joinCode') ?? false) {
        tx.update(groupRef, {'joinCode': FieldValue.delete()});
      }
      if (oldLookupRef != null && oldCode != code && oldLookupExists) {
        tx.delete(oldLookupRef);
      }
      return code;
    });
  }

  /// Resolves raw user input to the group it redeems to, or null when the
  /// code is malformed, unknown, or its group is gone, deleted or archived —
  /// which the security rules do not let anyone join by code. Normalises
  /// the input first: case, spaces and dashes are ignored.
  Future<JoinCodeMatch?> resolve(String raw, String viewerUid) async {
    final code = normalize(raw);
    if (code.length != codeLength || !code.split('').every(alphabet.contains)) {
      return null;
    }

    final codeSnap = await firestore.collection(collection).doc(code).get();
    final groupId = codeSnap.data()?['groupId'] as String?;
    if (!codeSnap.exists || groupId == null) return null;

    final groupRef = firestore.collection(GroupCollections.groups).doc(groupId);
    final groupSnap = await groupRef.get();
    if (!groupSnap.exists) return null;
    final group = Group.fromFirestore(groupSnap);
    if (group.deletedAt != null || group.isArchived) return null;

    final memberSnap = await groupRef
        .collection(GroupCollections.members)
        .doc(viewerUid)
        .get();
    return JoinCodeMatch(
      code: code,
      group: group,
      isMember: memberSnap.exists,
    );
  }
}
