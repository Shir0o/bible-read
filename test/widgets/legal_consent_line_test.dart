import 'package:bible_read/l10n/l10n.dart';
import 'package:bible_read/pages/auth_selection_page.dart';
import 'package:bible_read/pages/login_page.dart';
import 'package:bible_read/pages/settings_page.dart';
import 'package:bible_read/pages/signup_page.dart';
import 'package:bible_read/widgets/guest_account_sheet.dart';
import 'package:bible_read/widgets/legal_consent_line.dart';
import 'package:bible_read/widgets/notice_at_collection.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/src/pigeon/mocks.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:network_image_mock/network_image_mock.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _english = "By continuing, you confirm you're 13 or older and agree to "
    'our Terms of Service and Privacy Policy.';
const _spanish = 'Al continuar, confirmas que tienes 13 años o más y aceptas '
    'nuestros Términos del servicio y Política de privacidad.';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();

  setUpAll(() async {
    await Firebase.initializeApp();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> pump(
    WidgetTester tester,
    Widget home, {
    Locale locale = const Locale('en'),
    double textScale = 1,
  }) async {
    await mockNetworkImagesFor(() async {
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: home,
        ),
      );
      await tester.pumpAndSettle();
    });
  }

  final surfaces = <String, Widget Function()>{
    'SignupPage': () => SignupPage(
          auth: MockFirebaseAuth(),
          firestore: FakeFirebaseFirestore(),
        ),
    'LoginPage': () => LoginPage(
          auth: MockFirebaseAuth(),
          firestore: FakeFirebaseFirestore(),
        ),
    'AuthSelectionPage': () => AuthSelectionPage(
          auth: MockFirebaseAuth(),
          firestore: FakeFirebaseFirestore(),
        ),
    'GuestAccountSheet': () => Scaffold(
          body: GuestAccountSheet(
            auth: MockFirebaseAuth(),
            firestore: FakeFirebaseFirestore(),
          ),
        ),
    'SettingsPage signed out': () => SettingsPage(
          auth: MockFirebaseAuth(),
          firestore: FakeFirebaseFirestore(),
        ),
  };

  for (final MapEntry(key: name, value: build) in surfaces.entries) {
    testWidgets('$name shows the 13+ line with tappable links', (tester) async {
      await pump(tester, build());

      final line = find.text(_english, findRichText: true);
      expect(line, findsOneWidget);

      final links = <String>[];
      tester.widget<RichText>(line).text.visitChildren((span) {
        if (span is TextSpan && span.recognizer is TapGestureRecognizer) {
          links.add(span.text!);
        }
        return true;
      });
      expect(links, ['Terms of Service', 'Privacy Policy']);
    });
  }

  testWidgets('the 13+ line wraps on a small phone at 2x text in Spanish', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await pump(
      tester,
      const Scaffold(body: SingleChildScrollView(child: LegalConsentLine())),
      locale: const Locale('es'),
      textScale: 2,
    );

    final line = find.text(_spanish, findRichText: true);
    expect(line, findsOneWidget);
    expect(tester.getSize(line).width, lessThanOrEqualTo(320));
    expect(tester.takeException(), isNull);
  });

  testWidgets('NoticeAtCollection is Spanish under locale es', (tester) async {
    await pump(
      tester,
      const Scaffold(body: NoticeAtCollection()),
      locale: const Locale('es'),
    );

    expect(
      find.text(
        'Aviso en el momento de la recopilación: Recopilamos tu actividad de '
        'lectura y datos de diagnóstico para que la app funcione. Si inicias '
        'sesión con Google, Apple o correo electrónico, también recibimos tu '
        'nombre, tu correo y tu foto de perfil. No vendemos tu información '
        'personal. Política de privacidad y Términos del servicio.',
        findRichText: true,
      ),
      findsOneWidget,
    );
    expect(find.byType(LegalConsentLine), findsNothing);
  });
}
