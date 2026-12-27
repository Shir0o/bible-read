import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import 'account_linking_service.dart';
import 'error_logger.dart';
import 'private_user_data_service.dart';
import 'web_sign_in.dart';

/// Service abstraction for Apple Sign-In authentication.
abstract class AppleSignInService {
  /// Returns true if Apple Sign-In is supported on the current platform.
  bool get isSupported;

  /// Performs Apple authentication, exchanges credentials with Firebase,
  /// updates user display name if provided by Apple, and returns the [UserCredential].
  ///
  /// Returns `null` if the user cancels authorization.
  Future<UserCredential?> signIn();

  /// Obtains the [AuthCredential] from Apple without directly signing in,
  /// or returns `null` if cancelled.
  Future<AuthCredential?> getCredential() async => null;
}

/// Default production implementation of [AppleSignInService].
class DefaultAppleSignInService implements AppleSignInService {
  final FirebaseAuth auth;
  final FirebaseFirestore firestore;

  DefaultAppleSignInService({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
  })  : auth = auth ?? FirebaseAuth.instance,
        firestore = firestore ?? FirebaseFirestore.instance;

  @override
  bool get isSupported {
    if (kIsWeb) return true;
    return Platform.isIOS || Platform.isMacOS;
  }

  /// Generates a cryptographically secure random string of 32 characters.
  String _generateNonce([int length = 32]) {
    const charset =
        '0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._';
    final random = Random.secure();
    return List.generate(
      length,
      (_) => charset[random.nextInt(charset.length)],
    ).join();
  }

  /// Returns the sha256 of an input string.
  String _sha256ofString(String input) {
    final bytes = utf8.encode(input);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  @override
  Future<AuthCredential?> getCredential() async {
    // The web popup signs in directly; callers fall back to [signIn].
    if (kIsWeb) return null;
    final rawNonce = _generateNonce();
    final nonce = _sha256ofString(rawNonce);

    try {
      final appleCredential = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
        nonce: nonce,
      );

      final oauthProvider = OAuthProvider('apple.com');
      return oauthProvider.credential(
        idToken: appleCredential.identityToken,
        rawNonce: rawNonce,
      );
    } catch (error) {
      if (error is SignInWithAppleAuthorizationException) {
        if (error.code == AuthorizationErrorCode.canceled) {
          return null;
        }
      }
      rethrow;
    }
  }

  @override
  Future<UserCredential?> signIn() async {
    if (kIsWeb) return _signInWithPopup();
    final rawNonce = _generateNonce();
    final nonce = _sha256ofString(rawNonce);

    try {
      final appleCredential = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
        nonce: nonce,
      );

      final oauthProvider = OAuthProvider('apple.com');
      final authCredential = oauthProvider.credential(
        idToken: appleCredential.identityToken,
        rawNonce: rawNonce,
      );

      final userCredential = await auth.signInWithCredential(authCredential);
      final user = userCredential.user;

      if (user != null) {
        // Apple only provides user fullName on the very first sign-in request.
        final givenName = appleCredential.givenName ?? '';
        final familyName = appleCredential.familyName ?? '';
        await _saveProfile(user, '$givenName $familyName'.trim());
      }

      return userCredential;
    } catch (error, st) {
      if (error is SignInWithAppleAuthorizationException) {
        if (error.code == AuthorizationErrorCode.canceled) {
          // User tapped Cancel in native modal; return null without error
          return null;
        }
      }
      if (kDebugMode) {
        debugPrint('Sign in with Apple failed: $error');
      }
      ErrorLogger.log(error, st);
      rethrow;
    }
  }

  Future<UserCredential?> _signInWithPopup() async {
    try {
      final credential = await signInWithProviderPopup(
        AppleAuthProvider()
          ..addScope('email')
          ..addScope('name'),
        auth: auth,
        linkingService: AccountLinkingService(auth: auth, firestore: firestore),
      );
      final user = credential?.user;
      if (user != null) await _saveProfile(user, user.displayName ?? '');
      return credential;
    } catch (error, st) {
      ErrorLogger.log(error, st);
      rethrow;
    }
  }

  Future<void> _saveProfile(User user, String fullName) async {
    if (fullName.isNotEmpty) {
      if (user.displayName == null || user.displayName!.isEmpty) {
        await user.updateDisplayName(fullName);
      }
      await firestore.collection('users').doc(user.uid).set({
        'displayName': fullName,
      }, SetOptions(merge: true));
    }
    if (user.email != null) {
      await PrivateUserDataService(firestore: firestore)
          .saveEmail(user.uid, user.email);
    }
  }
}
