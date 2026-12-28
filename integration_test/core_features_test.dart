// The features a release can't go out without: signing in, marking today's
// reading, and starting a group. Runs the real app pages on a device, with
// stand-ins for the account and the database.
//
// CI: .github/workflows/core-check.yml.
import 'package:bible_read/pages/login_page.dart';
import 'package:bible_read/pages/main_page.dart';
import 'package:bible_read/services/google_sign_in_factory.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/src/pigeon/mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:integration_test/integration_test.dart';

import '../test/helpers/fake_google_sign_in_platform.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();

  late FakeFirebaseFirestore firestore;
  late MockFirebaseAuth auth;

  setUpAll(() async {
    await Firebase.initializeApp();
    GoogleSignInPlatform.instance = FakeGoogleSignInPlatform(
      user: const GoogleSignInUserData(
        id: 'u1',
        email: 'alex.sample@example.com',
        displayName: 'Alex Sample',
      ),
    );
  });

  void start({required bool signedIn}) {
    firestore = FakeFirebaseFirestore();
    auth = MockFirebaseAuth(
      signedIn: signedIn,
      mockUser: MockUser(
        uid: 'u1',
        email: 'alex.sample@example.com',
        displayName: 'Alex Sample',
      ),
    );
  }

  Widget mainPage() => MainPage(
        firestore: firestore,
        auth: auth,
        googleSignInProvider: createGoogleSignIn,
      );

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

  // The first screen after signing in.
  final checkIn = find.text('Did you read today?');

  testWidgets('sign in with email', (tester) async {
    start(signedIn: false);
    await openLogin(tester);
    await waitFor(tester, find.byKey(const Key('loginEmailField')));
    await tester.enterText(
      find.byKey(const Key('loginEmailField')),
      'alex.sample@example.com',
    );
    await tester.enterText(
      find.byKey(const Key('loginPasswordField')),
      'sample',
    );
    await tap(tester, find.text('Log in'));

    await waitFor(tester, checkIn);
    expect(auth.currentUser, isNotNull);
  });

  testWidgets('sign in with Google', (tester) async {
    start(signedIn: false);
    await openLogin(tester);
    await tap(tester, find.text('Continue with Google'));

    await waitFor(tester, checkIn);
    expect(auth.currentUser, isNotNull);
  });

  testWidgets("mark today's reading", (tester) async {
    start(signedIn: true);
    await tester.pumpWidget(MaterialApp(home: mainPage()));
    await waitFor(tester, checkIn);
    await tap(tester, find.text('I READ'));
    await waitFor(tester, find.text('Thank you for being here'));

    final days = await firestore
        .collection('users')
        .doc('u1')
        .collection('reading')
        .get();
    expect(days.docs.single.data()['read'], isTrue);
  });

  testWidgets('start a group', (tester) async {
    start(signedIn: true);
    await tester.pumpWidget(MaterialApp(home: mainPage()));
    await tap(tester, find.bySemanticsLabel('Dismiss check-in'));
    await tap(tester, find.text('Circle'));
    await tap(tester, find.text('Create a group'));
    await waitFor(tester, find.byKey(const Key('create_plan_title')));
    await tester.enterText(
      find.byKey(const Key('create_plan_title')),
      'Sample group',
    );
    await tap(tester, find.text('Start group plan'));
    await waitFor(tester, find.text('Done'));

    final group = (await firestore.collection('groups').get()).docs.single;
    expect(group.data()['name'], 'Sample group');
    expect(group.data()['ownerUid'], 'u1');
    expect(
      (await group.reference.collection('schedule').get()).docs,
      isNotEmpty,
    );
  });
}
