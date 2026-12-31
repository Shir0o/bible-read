import 'dart:async';

import 'package:bible_read/main.dart';
import 'package:bible_read/pages/check_in_page.dart';
import 'package:bible_read/pages/login_page.dart';
import 'package:bible_read/pages/main_page.dart';
import 'package:bible_read/pages/signup_page.dart';
import 'package:bible_read/services/join_code_service.dart';
import 'package:bible_read/services/vibration_service.dart';
import 'package:bible_read/services/web_count_service.dart';
import 'package:bible_read/theme/breakpoints.dart';
import 'package:bible_read/widgets/auth/web_landing.dart';
import 'package:bible_read/widgets/community/invite_welcome.dart';
import 'package:bible_read/widgets/responsive_scaffold.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/src/pigeon/mocks.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_google_sign_in_platform.dart';

class _Messaging extends Fake implements FirebaseMessaging {
  @override
  Future<String?> getToken({
    String? vapidKey,
    String? serviceWorkerScriptPath,
  }) async =>
      null;
}

class _Vibration extends VibrationService {
  @override
  Future<void> lightImpact() async {}

  @override
  Future<void> mediumImpact() async {}
}

/// Announces a new account at once but finishes the call only when [finish]
/// completes, as when sign-up is still saving the profile.
class _SlowAuth extends MockFirebaseAuth {
  _SlowAuth({super.mockUser});

  final finish = Completer<void>();

  @override
  Future<UserCredential> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    final credential = await super
        .createUserWithEmailAndPassword(email: email, password: password);
    await finish.future;
    return credential;
  }

  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    final credential = await super
        .signInWithEmailAndPassword(email: email, password: password);
    await finish.future;
    return credential;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();
  setUpAll(Firebase.initializeApp);

  final link = Uri.parse(JoinCodeService.shareLink('ABC234'));
  final invite = find.text('invite ABC234', skipOffstage: false);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    GoogleSignInPlatform.instance = FakeGoogleSignInPlatform(
      user: const GoogleSignInUserData(
        id: 'google',
        email: 'me@example.com',
        displayName: 'Me',
      ),
    );
  });
  tearDown(() => Breakpoints.debugWeb = null);

  Future<void> pumpApp(
    WidgetTester tester,
    FirebaseAuth auth, {
    Uri? link,
  }) async {
    final navigatorKey = GlobalKey<NavigatorState>();
    final before = incomingLinkHandler;
    addTearDown(() => incomingLinkHandler = before);
    incomingLinkHandler = IncomingLinkHandler(
      auth: auth,
      navigatorKey: navigatorKey,
      pageBuilder: (code) => Scaffold(body: Text('invite $code')),
    );
    // As on the website, which knows its address before the first frame.
    if (link != null) await incomingLinkHandler.handleUri(link);
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigatorKey,
        home: MainPage(
          auth: auth,
          firestore: FakeFirebaseFirestore(),
          messaging: _Messaging(),
          vibrationService: _Vibration(),
          googleSignInProvider: () => GoogleSignIn.instance,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// The invite is on top of the main page, was opened once, and stays closed
  /// after the reader leaves it.
  Future<void> expectInviteOnce(WidgetTester tester) async {
    // Long enough for Today to load, which otherwise opens the check-in.
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('invite ABC234'), findsOneWidget);
    expect(invite, findsOneWidget);
    expect(find.byType(MainPage, skipOffstage: false), findsOneWidget);
    expect(find.byType(CheckInPage, skipOffstage: false), findsNothing);
    expect(incomingLinkHandler.heldCode.value, isNull);

    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    expect(invite, findsNothing);
    expect(find.byType(ResponsiveScaffold), findsOneWidget);
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(text).last);
  }

  Future<void> fillLogin(WidgetTester tester) async {
    await tester.enterText(
        find.byKey(const Key('loginEmailField')), 'me@example.com');
    await tester.enterText(
        find.byKey(const Key('loginPasswordField')), 'password');
  }

  Future<void> fillSignup(WidgetTester tester) async {
    await tester.enterText(find.byType(TextFormField).first, 'Me');
    await tester.enterText(
        find.byKey(const Key('signupEmailField')), 'me@example.com');
    await tester.enterText(
        find.byKey(const Key('signupPasswordField')), 'password');
  }

  MockUser user() => MockUser(uid: 'me', displayName: 'Me');

  for (final web in const [false, true]) {
    final where = web ? 'website' : 'app';

    testWidgets('$where: the invite opens after an email login', (
      tester,
    ) async {
      Breakpoints.debugWeb = web;
      final auth = _SlowAuth(mockUser: user());
      await pumpApp(tester, auth);
      await incomingLinkHandler.handleUri(link);
      await tester.pumpAndSettle();

      await tapText(tester, 'I already have an account');
      await tester.pumpAndSettle();
      await fillLogin(tester);
      await tapText(tester, 'Log in');
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(LoginPage), findsOneWidget);
      expect(invite, findsNothing);

      auth.finish.complete();
      await tester.pumpAndSettle();
      await expectInviteOnce(tester);
    });

    testWidgets('$where: the invite opens after an email sign-up', (
      tester,
    ) async {
      Breakpoints.debugWeb = web;
      final auth = _SlowAuth();
      await pumpApp(tester, auth);
      await incomingLinkHandler.handleUri(link);
      await tester.pumpAndSettle();
      expect(
        find.byType(InviteWelcome),
        web ? findsOneWidget : findsNothing,
      );

      await tapText(tester, 'Create an account');
      await tester.pumpAndSettle();
      if (!web) {
        await tapText(tester, 'Sign up with email');
        await tester.pumpAndSettle();
      }
      await fillSignup(tester);
      await tapText(tester, 'Create account');
      // The reader is signed in, but the page has not moved on yet.
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(auth.currentUser, isNotNull);
      expect(find.byType(SignupPage), findsOneWidget);
      expect(invite, findsNothing);

      auth.finish.complete();
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.byType(InviteWelcome), findsNothing);
      }
      await expectInviteOnce(tester);
    });

    testWidgets('$where: the invite opens when a session is restored', (
      tester,
    ) async {
      Breakpoints.debugWeb = web;
      final auth = MockFirebaseAuth(mockUser: user());
      await pumpApp(tester, auth);
      await incomingLinkHandler.handleUri(link);
      await tester.pump();
      expect(invite, findsNothing);

      await auth.signInWithCredential(null);
      await tester.pumpAndSettle();
      await expectInviteOnce(tester);
    });

    testWidgets('$where: a link opens at once for a signed-in reader', (
      tester,
    ) async {
      Breakpoints.debugWeb = web;
      await pumpApp(tester, MockFirebaseAuth(mockUser: user(), signedIn: true));

      await incomingLinkHandler.handleUri(link);
      await tester.pumpAndSettle();
      expect(find.text('invite ABC234'), findsOneWidget);
      expect(invite, findsOneWidget);
    });
  }

  testWidgets('the invite opens after a Google login', (tester) async {
    await pumpApp(tester, MockFirebaseAuth(mockUser: user()));
    await incomingLinkHandler.handleUri(link);

    await tapText(tester, 'I already have an account');
    await tester.pumpAndSettle();
    await tapText(tester, 'Continue with Google');
    await tester.pumpAndSettle();
    await expectInviteOnce(tester);
  });

  testWidgets('the invite opens after Google on the account choices', (
    tester,
  ) async {
    await pumpApp(tester, MockFirebaseAuth(mockUser: user()));
    await incomingLinkHandler.handleUri(link);

    await tapText(tester, 'Create an account');
    await tester.pumpAndSettle();
    await tapText(tester, 'Continue with Google');
    await tester.pumpAndSettle();
    await expectInviteOnce(tester);
  });

  testWidgets('the invite opens after starting as a guest', (tester) async {
    await pumpApp(tester, MockFirebaseAuth());
    await incomingLinkHandler.handleUri(link);

    await tapText(tester, 'Start Reading');
    await tester.pumpAndSettle();
    await expectInviteOnce(tester);
  });

  testWidgets('a link opens at once over the login page for a guest', (
    tester,
  ) async {
    final auth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'guest', isAnonymous: true),
      signedIn: true,
    );
    await pumpApp(tester, auth);
    unawaited(
      tester.state<NavigatorState>(find.byType(Navigator).first).push(
            MaterialPageRoute<void>(
              builder: (_) => LoginPage(
                auth: auth,
                firestore: FakeFirebaseFirestore(),
                vibrationService: _Vibration(),
              ),
            ),
          ),
    );
    await tester.pumpAndSettle();

    await incomingLinkHandler.handleUri(link);
    await tester.pumpAndSettle();
    expect(find.text('invite ABC234'), findsOneWidget);
    expect(find.byType(LoginPage, skipOffstage: false), findsOneWidget);
  });

  group('website visitor counts', () {
    late List<String> sent;

    setUp(() {
      sent = [];
      final before = WebCountService.instance;
      addTearDown(() => WebCountService.instance = before);
      WebCountService.instance = WebCountService(
        send: (count) async => sent.add(count),
      );
      Breakpoints.debugWeb = true;
    });

    testWidgets('a visitor counts once, then again when they start', (
      tester,
    ) async {
      final auth = MockFirebaseAuth();
      await pumpApp(tester, auth);
      expect(sent, ['visits']);

      await tapText(tester, 'Start Reading');
      await tester.pumpAndSettle();
      await tapText(tester, 'Start without an account');
      await tester.pumpAndSettle();
      expect(auth.currentUser?.isAnonymous, isTrue);
      expect(sent, ['visits', 'guestStarts']);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
    });

    testWidgets('someone with an invite counts as an invite visit', (
      tester,
    ) async {
      await pumpApp(tester, MockFirebaseAuth(), link: link);
      expect(find.byType(InviteWelcome), findsOneWidget);
      expect(sent, ['inviteVisits']);
    });

    testWidgets('a signed-in reader is not a visitor, even after signing out', (
      tester,
    ) async {
      final auth = MockFirebaseAuth(signedIn: true, mockUser: user());
      await pumpApp(tester, auth);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      await auth.signOut();
      await tester.pumpAndSettle();
      expect(find.byType(WebLanding, skipOffstage: false), findsOneWidget);
      expect(sent, isEmpty);
    });
  });
}
