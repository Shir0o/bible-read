// Shared setup and helpers for the core checks. Stand-ins only: fake account
// and database, with made-up names and @example.com addresses.
import 'package:bible_read/pages/login_page.dart';
import 'package:bible_read/pages/main_page.dart';
import 'package:bible_read/services/google_sign_in_factory.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/src/pigeon/mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../test/helpers/fake_google_sign_in_platform.dart';

/// The stand-in reader the core checks sign in as.
const sampleUid = 'u1';
const sampleEmail = 'alex.sample@example.com';
const sampleName = 'Alex Sample';

/// The stand-in database and account for the current test.
late FakeFirebaseFirestore firestore;
late MockFirebaseAuth auth;

/// The fake's `clearPersistence` wipes its whole database, while the real one
/// only clears the device's offline cache. Signing out and deleting an account
/// call it, so keep the stand-in data.
class CoreCheckFirestore extends FakeFirebaseFirestore {
  @override
  Future<void> clearPersistence() async {}
}

/// A stand-in account whose auth streams replay the current reader, as
/// Firebase does for every new listener. The mock's broadcast streams do not,
/// so a page created right after signing out would wait forever.
class CoreCheckAuth extends MockFirebaseAuth {
  CoreCheckAuth({super.signedIn, super.mockUser});

  Stream<User?> _fromCurrent(Stream<User?> changes) async* {
    yield currentUser;
    yield* changes;
  }

  @override
  Stream<User?> authStateChanges() => _fromCurrent(super.authStateChanges());

  @override
  Stream<User?> userChanges() => _fromCurrent(super.userChanges());

  @override
  Stream<User?> idTokenChanges() => _fromCurrent(super.idTokenChanges());
}

/// Changes whenever the app is started or reopened, so no page state carries
/// over from one tree to the next.
UniqueKey _appKey = UniqueKey();

/// Starts Firebase once and clears on-device preferences before every test.
void setUpCoreCheck() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();

  setUpAll(() async {
    await Firebase.initializeApp();
    GoogleSignInPlatform.instance = FakeGoogleSignInPlatform(
      user: const GoogleSignInUserData(
        id: sampleUid,
        email: sampleEmail,
        displayName: sampleName,
      ),
    );
  });

  setUp(() async {
    // SharedPreferences is real on the device, so clear it between tests.
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
  });
}

/// A fresh stand-in account and database for one test. Pass [guest] when the
/// test starts signed out and lets the app create an anonymous reader.
void start({required bool signedIn, bool guest = false}) {
  firestore = CoreCheckFirestore();
  auth = guest
      ? CoreCheckAuth(signedIn: signedIn)
      : CoreCheckAuth(
          signedIn: signedIn,
          mockUser: MockUser(
            uid: sampleUid,
            email: sampleEmail,
            displayName: sampleName,
          ),
        );
  _appKey = UniqueKey();
}

Widget mainPage() => MainPage(
      key: _appKey,
      firestore: firestore,
      auth: auth,
      googleSignInProvider: createGoogleSignIn,
      deleteMessagingToken: () async {},
    );

/// Reopens the app on the same stand-in account and database, as a restart
/// would: a new widget tree and a new [UniqueKey], with no page state kept.
Future<void> reopenApp(WidgetTester tester) async {
  _appKey = UniqueKey();
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pumpWidget(MaterialApp(key: UniqueKey(), home: mainPage()));
}

// Some screens never stop moving, so wait for what should appear instead of
// for everything to settle.
Future<void> waitFor(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 200 && finder.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(finder, findsWidgets);
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> tap(WidgetTester tester, Finder finder) async {
  await waitFor(tester, finder);
  // The keyboard can slide up over what was just scrolled into view, so
  // scroll again until it can be tapped.
  for (var i = 0; i < 20; i++) {
    await tester.ensureVisible(finder.first);
    await tester.pump(const Duration(milliseconds: 300));
    if (finder.first.hitTestable().evaluate().isNotEmpty) break;
  }
  await tester.tap(finder.first);
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> openLogin(WidgetTester tester) => tester.pumpWidget(
      MaterialApp(
        home: LoginPage(
          auth: auth,
          firestore: firestore,
          googleSignInProvider: createGoogleSignIn,
          mainPageBuilder: (_) => mainPage(),
        ),
      ),
    );
