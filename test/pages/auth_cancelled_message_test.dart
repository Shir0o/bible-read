import 'package:bible_read/pages/login_page.dart';
import 'package:bible_read/pages/main_page.dart';
import 'package:bible_read/pages/welcome_page.dart';
import 'package:bible_read/services/error_logger.dart';
import 'package:bible_read/services/vibration_service.dart';
import 'package:bible_read/widgets/guest_account_sheet.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_core_platform_interface/src/pigeon/mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/fake_google_sign_in_platform.dart';

class NoOpVibrationService extends VibrationService {
  @override
  Future<void> warmUp() async {}

  @override
  Future<void> lightImpact() async {}
}

class MockCrashlytics extends Mock implements FirebaseCrashlytics {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();

  setUpAll(() async => Firebase.initializeApp());

  late MockCrashlytics crashlytics;

  // A platform with no user reports authentication as cancelled.
  setUp(() {
    GoogleSignInPlatform.instance = FakeGoogleSignInPlatform();
    crashlytics = MockCrashlytics();
    when(() => crashlytics.recordError(any(), any(), fatal: false))
        .thenAnswer((_) async {});
    ErrorLogger.crashlytics = crashlytics;
  });

  tearDown(ErrorLogger.resetForTest);

  void expectCancelRecorded() {
    verify(
      () => crashlytics.recordError(
        any(
          that: isA<GoogleSignInException>().having(
            (e) => e.code,
            'code',
            GoogleSignInExceptionCode.canceled,
          ),
        ),
        any(),
        fatal: false,
      ),
    ).called(1);
  }

  Future<void> cancelSignInFrom(WidgetTester tester, String entry) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MainPage(
          auth: MockFirebaseAuth(),
          firestore: FakeFirebaseFirestore(),
          vibrationService: NoOpVibrationService(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(entry));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Continue with Google'));
    await tester.tap(find.text('Continue with Google'));
    await tester.pumpAndSettle();

    expectCancelRecorded();

    // Kept where the sign-in happened.
    expect(find.text("Sign-in didn't finish. Please try again."), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(WelcomePage), findsOneWidget);
  }

  testWidgets('the cancelled message is cleared on leaving login', (
    tester,
  ) async {
    await cancelSignInFrom(tester, 'I already have an account');

    expect(find.byType(LoginPage), findsNothing);
    expect(find.text("Sign-in didn't finish. Please try again."), findsNothing);
  });

  testWidgets('the cancelled message is cleared on leaving sign-in selection', (
    tester,
  ) async {
    await cancelSignInFrom(tester, 'Create an account');

    expect(find.text("Sign-in didn't finish. Please try again."), findsNothing);
  });

  testWidgets('the guest sheet records a cancelled sign-in', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GuestAccountSheet(
            auth: MockFirebaseAuth(),
            firestore: FakeFirebaseFirestore(),
            vibrationService: NoOpVibrationService(),
          ),
        ),
      ),
    );
    await tester.ensureVisible(find.text('Continue with Google'));
    await tester.tap(find.text('Continue with Google'));
    await tester.pumpAndSettle();

    expectCancelRecorded();
  });
}
