import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'account_linking_service.dart';

/// Signs in with [provider] in a browser popup, linking the reader's guest
/// account when there is one. Returns `null` when the popup is closed.
///
/// Nothing may be awaited before the popup opens: browsers block popups that
/// do not follow directly from a click.
Future<UserCredential?> signInWithProviderPopup(
  AuthProvider provider, {
  required FirebaseAuth auth,
  required AccountLinkingService linkingService,
}) async {
  try {
    if (auth.currentUser?.isAnonymous ?? false) {
      return await linkingService.linkWithPopup(provider);
    }
    return await auth.signInWithPopup(provider);
  } on FirebaseAuthException catch (e) {
    if (e.code == 'popup-closed-by-user' ||
        e.code == 'cancelled-popup-request') {
      return null;
    }
    rethrow;
  }
}

/// Google sign-in for the web. Reports a closed popup the way the mobile
/// plugin reports a cancelled sign-in, so callers handle both the same.
Future<UserCredential> signInWithGooglePopup({
  required FirebaseAuth auth,
  required FirebaseFirestore firestore,
}) async {
  final credential = await signInWithProviderPopup(
    GoogleAuthProvider(),
    auth: auth,
    linkingService: AccountLinkingService(auth: auth, firestore: firestore),
  );
  if (credential == null) {
    throw const GoogleSignInException(
      code: GoogleSignInExceptionCode.canceled,
    );
  }
  return credential;
}
