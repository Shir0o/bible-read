import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/src/pigeon/mocks.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'package:bible_read/pages/signup_page.dart';
import 'package:bible_read/pages/main_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:bible_read/services/vibration_service.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'dart:io';
import 'dart:async';
import '../helpers/fake_google_sign_in_platform.dart';
import 'package:bible_read/l10n/app_localizations.dart';
import 'package:bible_read/theme/app_theme.dart';
import 'package:bible_read/theme/breakpoints.dart';

class MockHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return MockHttpClient();
  }
}

class MockHttpClient extends Fake implements HttpClient {
  @override
  bool autoUncompress = true;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    return MockHttpClientRequest();
  }
}

class MockHttpClientRequest extends Fake implements HttpClientRequest {
  @override
  Future<HttpClientResponse> close() async {
    return MockHttpClientResponse();
  }
}

class MockHttpClientResponse extends Fake implements HttpClientResponse {
  @override
  int get statusCode => 200;

  @override
  int get contentLength => 0;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.empty().listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }
}

class RecordingAuth extends MockFirebaseAuth {
  bool createCalled = false;
  String? email;
  String? password;

  RecordingAuth({super.mockUser}) : super();

  @override
  Future<UserCredential> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) {
    createCalled = true;
    this.email = email;
    this.password = password;
    return super.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
  }
}

class MockVibrationService extends VibrationService {
  MockVibrationService() : super();

  @override
  Future<void> lightImpact() async {}

  @override
  Future<void> mediumImpact() async {}
}

class FakeFirebaseMessaging extends Fake implements FirebaseMessaging {
  @override
  Future<String?> getToken({
    String? vapidKey,
    String? serviceWorkerScriptPath,
  }) async =>
      'fake_token';
}

class _FakeUserCredential extends Fake implements UserCredential {
  _FakeUserCredential(this.user);

  @override
  final User user;
}

// ignore: must_be_immutable
class _Guest extends MockUser {
  _Guest({this.linkError}) : super(uid: 'guest', isAnonymous: true);

  final String? linkError;
  AuthCredential? linked;

  @override
  Future<UserCredential> linkWithCredential(AuthCredential credential) async {
    linked = credential;
    if (linkError != null) throw FirebaseAuthException(code: linkError!);
    return _FakeUserCredential(
      MockUser(uid: uid, email: 'user@example.com'),
    );
  }
}

class _GuestAuth extends RecordingAuth {
  _GuestAuth(this.guest) : super(mockUser: guest) {
    signInAnonymously();
  }

  final _Guest guest;

  bool signInCalled = false;

  @override
  Future<UserCredential> signInWithCredential(AuthCredential? credential) {
    signInCalled = true;
    return Future.value(_FakeUserCredential(MockUser(uid: 'existing')));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = MockHttpOverrides();
  setupFirebaseCoreMocks();

  setUpAll(() async {
    await Firebase.initializeApp();
  });

  setUp(() {
    GoogleSignInPlatform.instance = FakeGoogleSignInPlatform();
  });

  testWidgets('SignupPage creates account, writes user doc and navigates', (
    tester,
  ) async {
    final firestore = FakeFirebaseFirestore();
    final auth = RecordingAuth();
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(
      MaterialApp(
        home: SignupPage(
          auth: auth,
          firestore: firestore,
          vibrationService: MockVibrationService(),
          googleSignInProvider: () => GoogleSignIn.instance,
          mainPageBuilder: (_) => MainPage(
            auth: auth, // Pass same auth so it sees logged in user
            firestore: firestore,
            messaging: FakeFirebaseMessaging(),
            vibrationService: MockVibrationService(),
          ),
        ),
      ),
    );

    // Enter Full Name
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Full name'),
      'Test User',
    );

    // Enter Email
    await tester.enterText(
      find.byKey(const Key('signupEmailField')),
      'user@example.com',
    );

    // Enter Password
    await tester.enterText(
      find.byKey(const Key('signupPasswordField')),
      'password',
    );

    // Tap Create Account
    await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
    await tester.pumpAndSettle();

    expect(auth.createCalled, isTrue);
    expect(auth.email, 'user@example.com');
    expect(auth.password, 'password');

    final uid = auth.currentUser!.uid;
    final doc = await firestore.collection('users').doc(uid).get();
    expect(doc.exists, isTrue);
    expect(doc.data()!['name'], 'Test User');
    expect(doc.data()!.containsKey('email'), isFalse);
    final privateDoc = await firestore
        .collection('users')
        .doc(uid)
        .collection('private')
        .doc('profile')
        .get();
    expect(privateDoc.data()?['email'], 'user@example.com');

    // Check if display name was updated
    expect(auth.currentUser!.displayName, 'Test User');

    expect(find.byType(MainPage, skipOffstage: false), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('SignupPage shows validation errors for empty fields', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SignupPage(
          auth: RecordingAuth(),
          firestore: FakeFirebaseFirestore(),
          vibrationService: MockVibrationService(),
          googleSignInProvider: () => GoogleSignIn.instance,
        ),
      ),
    );

    // Tap Create Account without entering anything
    await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
    await tester.pump();

    expect(find.text('Please fill in all fields'), findsAtLeast(3));
    expect(
      find.widgetWithText(SnackBar, 'Please fill in all fields'),
      findsOneWidget,
    );
  });

  testWidgets('SignupPage shows error for invalid email', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SignupPage(
          auth: RecordingAuth(),
          firestore: FakeFirebaseFirestore(),
          vibrationService: MockVibrationService(),
          googleSignInProvider: () => GoogleSignIn.instance,
        ),
      ),
    );

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Full name'),
      'Test User',
    );
    await tester.enterText(
      find.byKey(const Key('signupEmailField')),
      'invalid-email',
    );
    await tester.enterText(
      find.byKey(const Key('signupPasswordField')),
      'password',
    );

    await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
    await tester.pump();

    expect(find.text('Please enter a valid email address'), findsAtLeast(1));
    expect(
      find.widgetWithText(SnackBar, 'Please enter a valid email address'),
      findsOneWidget,
    );
  });

  testWidgets('SignupPage shows error for short password', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SignupPage(
          auth: RecordingAuth(),
          firestore: FakeFirebaseFirestore(),
          vibrationService: MockVibrationService(),
          googleSignInProvider: () => GoogleSignIn.instance,
        ),
      ),
    );

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Full name'),
      'Test User',
    );
    await tester.enterText(
      find.byKey(const Key('signupEmailField')),
      'user@example.com',
    );
    await tester.enterText(
      find.byKey(const Key('signupPasswordField')),
      '12345',
    );

    await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
    await tester.pump();

    expect(
      find.text('Password must be at least 6 characters'),
      findsAtLeast(1),
    );
    expect(
      find.widgetWithText(SnackBar, 'Password must be at least 6 characters'),
      findsOneWidget,
    );
  });

  testWidgets('dynamic clear buttons appear and clear input', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SignupPage(
          auth: RecordingAuth(),
          firestore: FakeFirebaseFirestore(),
          vibrationService: MockVibrationService(),
          googleSignInProvider: () => GoogleSignIn.instance,
        ),
      ),
    );

    final nameFieldFinder = find.widgetWithText(TextFormField, 'Full name');
    final emailFieldFinder = find.byKey(const Key('signupEmailField'));

    // Initially no clear buttons are visible
    expect(
      find.descendant(of: nameFieldFinder, matching: find.byIcon(Icons.clear)),
      findsNothing,
    );
    expect(
      find.descendant(of: emailFieldFinder, matching: find.byIcon(Icons.clear)),
      findsNothing,
    );

    // Enter name
    await tester.enterText(nameFieldFinder, 'John');
    await tester.pump();

    // Name clear button should appear
    final nameClearFinder = find.descendant(
      of: nameFieldFinder,
      matching: find.byIcon(Icons.clear),
    );
    expect(nameClearFinder, findsOneWidget);

    // Enter email
    await tester.enterText(emailFieldFinder, 'john@example.com');
    await tester.pump();

    // Email clear button should appear
    final emailClearFinder = find.descendant(
      of: emailFieldFinder,
      matching: find.byIcon(Icons.clear),
    );
    expect(emailClearFinder, findsOneWidget);

    // Tap clear name
    await tester.tap(nameClearFinder);
    await tester.pump();

    // Name field should be cleared
    final nameTextField = find.descendant(
      of: nameFieldFinder,
      matching: find.byType(TextField),
    );
    expect(tester.widget<TextField>(nameTextField).controller?.text, isEmpty);
    expect(
      find.descendant(of: nameFieldFinder, matching: find.byIcon(Icons.clear)),
      findsNothing,
    );

    // Tap clear email
    await tester.tap(emailClearFinder);
    await tester.pump();

    // Email field should be cleared
    final emailTextField = find.descendant(
      of: emailFieldFinder,
      matching: find.byType(TextField),
    );
    expect(tester.widget<TextField>(emailTextField).controller?.text, isEmpty);
    expect(
      find.descendant(of: emailFieldFinder, matching: find.byIcon(Icons.clear)),
      findsNothing,
    );
  });

  testWidgets('Social button has correct semantics and tooltip', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SignupPage(
          auth: RecordingAuth(),
          firestore: FakeFirebaseFirestore(),
          vibrationService: MockVibrationService(),
          googleSignInProvider: () => GoogleSignIn.instance,
        ),
      ),
    );

    // Verify Tooltip matches label
    expect(find.byTooltip('Sign in with Google'), findsOneWidget);

    // Verify Semantics
    // We look for a Semantics widget with the specific label
    final semanticHandle = tester.ensureSemantics();
    expect(find.bySemanticsLabel('Sign in with Google'), findsOneWidget);
    semanticHandle.dispose();
  });

  testWidgets('Terms and Privacy links have tap recognizers', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SignupPage(
          auth: RecordingAuth(),
          firestore: FakeFirebaseFirestore(),
          vibrationService: MockVibrationService(),
          googleSignInProvider: () => GoogleSignIn.instance,
        ),
      ),
    );

    // Collect every TextSpan under a RichText, at any depth: Text.rich wraps
    // the caller's span in one of its own.
    List<TextSpan> spansOf(RichText widget) {
      final spans = <TextSpan>[];
      widget.text.visitChildren((span) {
        if (span is TextSpan) spans.add(span);
        return true;
      });
      return spans;
    }

    final richTextFinder = find.byWidgetPredicate((widget) {
      if (widget is! RichText) return false;
      final texts = spansOf(widget).map((s) => s.text).toSet();
      return texts.contains('Terms of Service') &&
          texts.contains('Privacy Policy');
    });

    expect(richTextFinder, findsOneWidget);

    final spans = spansOf(tester.widget<RichText>(richTextFinder));

    final termsSpan = spans.firstWhere((s) => s.text == 'Terms of Service');
    expect(termsSpan.recognizer, isNotNull);
    expect(termsSpan.recognizer, isA<TapGestureRecognizer>());

    final privacySpan = spans.firstWhere((s) => s.text == 'Privacy Policy');
    expect(privacySpan.recognizer, isNotNull);
    expect(privacySpan.recognizer, isA<TapGestureRecognizer>());
  });

  testWidgets('Log in link has correct semantics and tooltip', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SignupPage(
          auth: RecordingAuth(),
          firestore: FakeFirebaseFirestore(),
          vibrationService: MockVibrationService(),
          googleSignInProvider: () => GoogleSignIn.instance,
        ),
      ),
    );

    // Scroll to the bottom to ensure the link is visible
    final loginTextFinder = find.text('Log in');

    // Ensure it is visible by scrolling
    await tester.dragUntilVisible(
      loginTextFinder,
      find.byType(SingleChildScrollView),
      const Offset(0, -200),
    );
    await tester.pumpAndSettle();

    // Verify Semantics
    final semanticsHandle = tester.ensureSemantics();
    expect(
      tester.getSemantics(find.byKey(const Key('loginLinkSemantics'))),
      matchesSemantics(label: 'Log in', isButton: true),
    );
    semanticsHandle.dispose();

    // Verify Tooltip
    expect(find.byTooltip('Log in'), findsOneWidget);
  });

  group('guest sign up', () {
    late FakeFirebaseFirestore firestore;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      firestore = FakeFirebaseFirestore();
      await firestore.doc('users/guest').set({'currentStreak': 3});
      await firestore.doc('users/guest/reading/2026-10-20').set({'read': true});
    });
    tearDown(() => Breakpoints.debugWeb = null);

    Future<void> pump(
      WidgetTester tester,
      FirebaseAuth auth, {
      bool web = false,
    }) async {
      Breakpoints.debugWeb = web;
      tester.view.physicalSize =
          web ? const Size(1440, 900) : const Size(600, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.appTheme(AppTheme.designLightScheme),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: SignupPage(
            auth: auth,
            firestore: firestore,
            vibrationService: MockVibrationService(),
            googleSignInProvider: () => GoogleSignIn.instance,
            mainPageBuilder: (_) => const SizedBox(key: Key('home')),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
    }

    Future<void> submitEmail(WidgetTester tester) async {
      await tester.enterText(find.byType(TextFormField).first, 'Test User');
      await tester.enterText(
        find.byKey(const Key('signupEmailField')),
        'user@example.com',
      );
      await tester.enterText(
        find.byKey(const Key('signupPasswordField')),
        'password',
      );
      await tapAndSettle(
        tester,
        find.widgetWithText(FilledButton, 'Create account'),
      );
    }

    Future<void> tapGoogle(WidgetTester tester) async {
      GoogleSignInPlatform.instance = FakeGoogleSignInPlatform(
        user: const GoogleSignInUserData(
          email: 'user@example.com',
          id: 'google-id',
        ),
      );
      await tapAndSettle(tester, find.byTooltip('Sign in with Google'));
    }

    for (final (layout, web) in [('phone', false), ('website', true)]) {
      testWidgets('with email on the $layout keeps the account and reading', (
        tester,
      ) async {
        final auth = _GuestAuth(_Guest());
        await pump(tester, auth, web: web);
        await submitEmail(tester);

        expect(auth.currentUser!.uid, 'guest');
        expect(auth.createCalled, isFalse);
        final linked = auth.guest.linked! as EmailAuthCredential;
        expect(linked.email, 'user@example.com');
        expect(linked.password, 'password');
        final reading =
            await firestore.doc('users/guest/reading/2026-10-20').get();
        expect(reading.exists, isTrue);
        final doc = await firestore.doc('users/guest').get();
        expect(doc.data()!['currentStreak'], 3);
        expect(doc.data()!['name'], 'Test User');
        final profile =
            await firestore.doc('users/guest/private/profile').get();
        expect(profile.data()?['email'], 'user@example.com');
        expect(find.byKey(const Key('home')), findsOneWidget);
      });
    }

    testWidgets('with an email already in use leaves the guest as is', (
      tester,
    ) async {
      final auth = _GuestAuth(_Guest(linkError: 'email-already-in-use'));
      await pump(tester, auth);
      await submitEmail(tester);

      expect(find.byType(SnackBar), findsOneWidget);
      expect(auth.currentUser!.uid, 'guest');
      expect(auth.createCalled, isFalse);
      expect(auth.signInCalled, isFalse);
      final reading =
          await firestore.doc('users/guest/reading/2026-10-20').get();
      expect(reading.exists, isTrue);
      final doc = await firestore.doc('users/guest').get();
      expect(doc.data(), {'currentStreak': 3});
      expect(find.byType(SignupPage), findsOneWidget);
    });

    testWidgets('with Google on a phone links the guest', (tester) async {
      final auth = _GuestAuth(_Guest());
      await pump(tester, auth);
      await tapGoogle(tester);

      expect(auth.guest.linked, isNotNull);
      expect(auth.signInCalled, isFalse);
      expect(auth.currentUser!.uid, 'guest');
      expect(find.byKey(const Key('home')), findsOneWidget);
    });

    testWidgets('with a Google account already in use merges the reading', (
      tester,
    ) async {
      final auth = _GuestAuth(_Guest(linkError: 'credential-already-in-use'));
      await pump(tester, auth);
      await tapGoogle(tester);

      expect(auth.guest.linked, isNotNull);
      expect(auth.signInCalled, isTrue);
      final merged = await firestore.collection('users/existing/reading').get();
      expect(merged.docs.map((doc) => doc.id), ['2026-10-20']);
    });
  });
}
