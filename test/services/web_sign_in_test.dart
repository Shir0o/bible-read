import 'package:bible_read/services/web_sign_in.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';

class _FakeUserCredential extends Fake implements UserCredential {
  _FakeUserCredential(this.user);

  @override
  final User user;
}

class _Auth extends MockFirebaseAuth {
  _Auth({super.mockUser, super.signedIn, this.popupError, this.existing});

  final FirebaseAuthException? popupError;

  /// The account an already-used credential belongs to.
  final User? existing;

  @override
  Future<UserCredential> signInWithPopup(AuthProvider provider) async {
    if (popupError != null) throw popupError!;
    return _FakeUserCredential(MockUser(uid: 'new'));
  }

  @override
  Future<UserCredential> signInWithCredential(AuthCredential? credential) =>
      Future.value(_FakeUserCredential(existing!));
}

// ignore: must_be_immutable
class _Guest extends MockUser {
  _Guest({this.popupError}) : super(uid: 'guest', isAnonymous: true);

  final FirebaseAuthException? popupError;

  @override
  Future<UserCredential> linkWithPopup(AuthProvider provider) async {
    if (popupError != null) throw popupError!;
    return _FakeUserCredential(this);
  }
}

void main() {
  late FakeFirebaseFirestore firestore;
  setUp(() => firestore = FakeFirebaseFirestore());

  test('signs in with a popup', () async {
    final result = await signInWithGooglePopup(
      auth: _Auth(),
      firestore: firestore,
    );
    expect(result.user!.uid, 'new');
  });

  test('links the guest account instead of replacing it', () async {
    final result = await signInWithGooglePopup(
      auth: _Auth(mockUser: _Guest(), signedIn: true),
      firestore: firestore,
    );
    expect(result.user!.uid, 'guest');
  });

  test('merges the guest into an account that already exists', () async {
    await firestore.doc('users/guest/reading/2026-10-20').set({
      'read': true,
      'timestamp': Timestamp.fromDate(DateTime(2026, 10, 20)),
    });
    final result = await signInWithGooglePopup(
      auth: _Auth(
        mockUser: _Guest(
          popupError: FirebaseAuthException(
            code: 'credential-already-in-use',
            credential: GoogleAuthProvider.credential(idToken: 'token'),
          ),
        ),
        signedIn: true,
        existing: MockUser(uid: 'existing'),
      ),
      firestore: firestore,
    );
    expect(result.user!.uid, 'existing');
    final merged = await firestore.collection('users/existing/reading').get();
    expect(merged.docs.map((doc) => doc.id), ['2026-10-20']);
  });

  test('a closed popup counts as cancelled, like on mobile', () async {
    await expectLater(
      signInWithGooglePopup(
        auth: _Auth(
          popupError: FirebaseAuthException(code: 'popup-closed-by-user'),
        ),
        firestore: firestore,
      ),
      throwsA(
        isA<GoogleSignInException>().having(
          (e) => e.code,
          'code',
          GoogleSignInExceptionCode.canceled,
        ),
      ),
    );
  });

  test('other failures are passed on', () async {
    await expectLater(
      signInWithGooglePopup(
        auth: _Auth(popupError: FirebaseAuthException(code: 'popup-blocked')),
        firestore: firestore,
      ),
      throwsA(isA<FirebaseAuthException>()),
    );
  });
}
