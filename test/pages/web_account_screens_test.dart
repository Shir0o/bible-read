import 'package:bible_read/l10n/app_localizations.dart';
import 'package:bible_read/pages/login_page.dart';
import 'package:bible_read/pages/main_page.dart';
import 'package:bible_read/pages/settings_page.dart';
import 'package:bible_read/pages/signup_page.dart';
import 'package:bible_read/pages/welcome_page.dart';
import 'package:bible_read/services/apple_sign_in_service.dart';
import 'package:bible_read/services/locale_service.dart';
import 'package:bible_read/theme/app_theme.dart';
import 'package:bible_read/theme/breakpoints.dart';
import 'package:bible_read/widgets/community/invite_welcome.dart';
import 'package:bible_read/widgets/guest_account_sheet.dart';
import 'package:bible_read/widgets/legal_consent_line.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Apple implements AppleSignInService {
  int signIns = 0;

  @override
  bool get isSupported => true;

  @override
  Future<AuthCredential?> getCredential() async => null;

  @override
  Future<UserCredential?> signIn() async {
    signIns++;
    return null;
  }
}

class _Messaging extends Fake implements FirebaseMessaging {
  @override
  Future<String?> getToken({
    String? vapidKey,
    String? serviceWorkerScriptPath,
  }) async =>
      null;
}

const _phone = Size(390, 844);
const _tablet = Size(834, 1194);
const _laptop = Size(1440, 900);
const _narrow = Size(320, 640);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();
  setUpAll(Firebase.initializeApp);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Breakpoints.debugWeb = true;
  });
  tearDown(() {
    Breakpoints.debugWeb = null;
    LocaleService.locale.value = null;
  });

  Future<void> pump(
    WidgetTester tester,
    Widget page, {
    required Size size,
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.appTheme(AppTheme.designLightScheme),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: page,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  LoginPage login(AppleSignInService apple) => LoginPage(
        auth: MockFirebaseAuth(),
        firestore: FakeFirebaseFirestore(),
        appleSignInService: apple,
      );

  SignupPage signup(AppleSignInService apple, {VoidCallback? onStart}) =>
      SignupPage(
        auth: MockFirebaseAuth(),
        firestore: FakeFirebaseFirestore(),
        appleSignInService: apple,
        onStartWithoutAccount: onStart,
      );

  MockFirebaseAuth signedIn({bool guest = false}) => MockFirebaseAuth(
        signedIn: true,
        mockUser: MockUser(
          uid: 'u1',
          displayName: 'Sam Rivera',
          email: 'sam@example.com',
          isAnonymous: guest,
          photoURL: '',
        ),
      );

  SettingsPage settings({bool guest = false}) => SettingsPage(
        auth: signedIn(guest: guest),
        firestore: FakeFirebaseFirestore(),
        appleSignInService: _Apple(),
      );

  for (final (name, size, scale) in [
    ('phone', _phone, 1.0),
    ('tablet', _tablet, 1.0),
    ('laptop', _laptop, 1.0),
    ('320px wide', _narrow, 1.0),
    ('320px wide at 2x text', _narrow, 2.0),
    ('600px wide at 2x text', const Size(600, 900), 2.0),
    ('1100px wide at 2x text', const Size(1100, 800), 2.0),
  ]) {
    testWidgets('landing fits $name and its ways in work', (tester) async {
      var started = 0;
      var loggedIn = 0;
      await pump(
        tester,
        WelcomePage(
          onStartReading: () => fail('the website asks about an account first'),
          onGetStarted: () => started++,
          onLogin: () => loggedIn++,
        ),
        size: size,
        textScale: scale,
      );

      expect(tester.takeException(), isNull);
      expect(find.textContaining('Read Together'), findsOneWidget);
      expect(find.text('Read with your group'), findsOneWidget);
      await tapVisible(tester, find.text('Start Reading').first);
      await tapVisible(tester, find.text('I already have an account'));
      expect(started, 1);
      expect(loggedIn, 1);
    });

    testWidgets('log in fits $name, with consent by the buttons',
        (tester) async {
      await pump(tester, login(_Apple()), size: size, textScale: scale);

      expect(tester.takeException(), isNull);
      expect(find.text('Continue with Google'), findsOneWidget);
      expect(find.text('Continue with Apple'), findsOneWidget);
      expect(find.byType(LegalConsentLine), findsOneWidget);
      expect(find.byKey(const Key('loginEmailField')), findsOneWidget);
    });

    testWidgets('sign up fits $name, and can start without an account',
        (tester) async {
      var guests = 0;
      final apple = _Apple();
      await pump(
        tester,
        signup(apple, onStart: () => guests++),
        size: size,
        textScale: scale,
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(LegalConsentLine), findsOneWidget);
      await tapVisible(tester, find.text('Continue with Apple'));
      expect(apple.signIns, 1);
      await tapVisible(tester, find.text('Start without an account'));
      expect(guests, 1);
    });

    testWidgets('settings fit $name', (tester) async {
      await pump(tester, settings(), size: size, textScale: scale);

      expect(tester.takeException(), isNull);
      expect(find.text('Sam Rivera'), findsOneWidget);
      expect(find.text('Language'), findsOneWidget);
      expect(find.text('Daily reminder'), findsNothing);
    });

    testWidgets('guest settings fit $name', (tester) async {
      await pump(
        tester,
        settings(guest: true),
        size: size,
        textScale: scale,
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Back up your reading'), findsOneWidget);
      expect(find.byType(LegalConsentLine), findsOneWidget);
      expect(find.text('Notifications'), findsNothing);
    });

    testWidgets('guest sign-in fits $name', (tester) async {
      await pump(
        tester,
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showGuestAccountSheet(
                context,
                auth: signedIn(guest: true),
                firestore: FakeFirebaseFirestore(),
                appleSignInService: _Apple(),
              ),
              child: const Text('open'),
            ),
          ),
        ),
        size: size,
        textScale: scale,
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        find.byType(Dialog),
        size.width < 600 ? findsNothing : findsOneWidget,
      );
      expect(find.text('Continue with Apple'), findsOneWidget);
      expect(find.byType(LegalConsentLine), findsOneWidget);
      await tapVisible(tester, find.byTooltip('Close'));
      expect(find.text('Continue with Apple'), findsNothing);
    });
  }

  testWidgets('Tab reaches both links in the consent line', (tester) async {
    await pump(tester, login(_Apple()), size: _laptop);

    final reached = <FocusNode>{};
    for (var i = 0; i < 20; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final focus = FocusManager.instance.primaryFocus!;
      if (focus.context!.findAncestorWidgetOfExactType<LegalConsentLine>() !=
          null) {
        reached.add(focus);
      }
    }
    expect(reached, hasLength(2));
  });

  testWidgets('show and hide the password', (tester) async {
    await pump(tester, login(_Apple()), size: _laptop);

    await tapVisible(tester, find.text('Show'));
    expect(find.text('Hide'), findsOneWidget);
  });

  testWidgets('the apps sign up without an Apple button', (tester) async {
    Breakpoints.debugWeb = false;
    await pump(tester, signup(_Apple()), size: _tablet);

    expect(find.text('Continue with Apple'), findsNothing);
    expect(find.text('Start without an account'), findsNothing);
  });

  testWidgets('choosing a language on the website', (tester) async {
    await pump(tester, settings(), size: _laptop);

    await tapVisible(tester, find.text('Español'));
    expect(LocaleService.locale.value, const Locale('es'));
    await tapVisible(tester, find.text("Browser's language"));
    expect(LocaleService.locale.value, isNull);
  });

  final frontPages = <String, Widget>{
    'the front page': WelcomePage(onGetStarted: () {}, onLogin: () {}),
    'the invite page': InviteWelcome(
      code: 'K7M4QD',
      onCreateAccount: () {},
      onLogin: () {},
    ),
  };
  for (final MapEntry(key: name, value: page) in frontPages.entries) {
    for (final size in [_narrow, _phone, _tablet, _laptop]) {
      testWidgets('switching language at the top of $name at ${size.width}',
          (tester) async {
        await pump(tester, page, size: size);

        final spanish = find.text('Español').first;
        if (name == 'the front page') {
          expect(tester.getRect(spanish).bottom, lessThan(140));
        }
        await tapVisible(tester, spanish);
        expect(LocaleService.locale.value, const Locale('es'));

        await tester.binding.setLocale('es', '');
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tapVisible(tester, find.text('English').first);
        expect(LocaleService.locale.value, const Locale('en'));
      });
    }
  }

  testWidgets(
    'the invite page offers the app only where it can be installed',
    (tester) async {
      final phone = defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS;
      for (final size in [_narrow, _phone, _tablet, _laptop]) {
        await pump(
          tester,
          InviteWelcome(
            code: 'K7M4QD',
            onCreateAccount: () {},
            onLogin: () {},
          ),
          size: size,
          textScale: 2,
        );
        expect(tester.takeException(), isNull);
        expect(
          find.text('Open in the app'),
          phone ? findsOneWidget : findsNothing,
        );
      }
    },
    variant: TargetPlatformVariant.all(),
  );

  testWidgets('a guest is asked about deleting reading, not an account',
      (tester) async {
    await pump(tester, settings(guest: true), size: _laptop);

    await tapVisible(tester, find.text('Delete reading data'));
    expect(find.text('Delete your reading?'), findsOneWidget);
    expect(find.text('Delete reading'), findsOneWidget);
  });

  testWidgets('a signed-out visitor can start reading without an account',
      (tester) async {
    final auth = MockFirebaseAuth();
    await pump(
      tester,
      MainPage(
        auth: auth,
        firestore: FakeFirebaseFirestore(),
        messaging: _Messaging(),
      ),
      size: _laptop,
    );

    await tapVisible(tester, find.text('Start Reading').first);
    expect(find.byType(SignupPage), findsOneWidget);
    await tapVisible(tester, find.text('Start without an account'));

    expect(find.byType(SignupPage), findsNothing);
    expect(auth.currentUser?.isAnonymous, isTrue);
  });
}
