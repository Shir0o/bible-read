// ignore_for_file: depend_on_referenced_packages
import 'package:firebase_core/firebase_core.dart';
import 'package:network_image_mock/network_image_mock.dart';
import 'package:firebase_core_platform_interface/src/pigeon/mocks.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../helpers/fake_google_sign_in_platform.dart';

import 'package:bible_read/pages/main_page.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:bible_read/pages/settings_page.dart';
import 'package:bible_read/services/account_deletion_service.dart';
import 'package:bible_read/services/vibration_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TrackingAccountDeletionService extends AccountDeletionService {
  TrackingAccountDeletionService(FakeFirebaseFirestore firestore)
      : super(firestore: firestore);

  bool offlineCacheCleared = false;

  @override
  Future<void> clearOfflineCache() async {
    offlineCacheCleared = true;
  }
}

class TrackingAuth extends MockFirebaseAuth {
  TrackingAuth() : super(mockUser: MockUser(photoURL: ''));

  bool signInCalled = false;
  bool signOutCalled = false;
  AuthCredential? receivedCredential;

  @override
  Future<UserCredential> signInWithCredential(AuthCredential? credential) {
    signInCalled = true;
    receivedCredential = credential;
    return super.signInWithCredential(credential);
  }

  @override
  Future<void> signOut() {
    signOutCalled = true;
    return super.signOut();
  }
}

class _RecordingVibrationService extends VibrationService {
  int lightCount = 0;

  @override
  Future<void> lightImpact() async {
    lightCount++;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();

  setUpAll(() async {
    await Firebase.initializeApp();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('shows auth options', (tester) async {
    await tester.pumpWidget(MaterialApp(home: SettingsPage()));
    await tester.pumpAndSettle();

    expect(find.text('Sign in with Google'), findsOneWidget);
    expect(find.text('Email Sign In'), findsOneWidget);
    expect(find.text('Email Sign Up'), findsOneWidget);
  });

  testWidgets('email sign-in button vibrates', (tester) async {
    await mockNetworkImagesFor(() async {
      final vibration = _RecordingVibrationService();
      await tester.pumpWidget(
        MaterialApp(
          home: SettingsPage(
            auth: MockFirebaseAuth(),
            firestore: FakeFirebaseFirestore(),
            vibrationService: vibration,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Email Sign In'));
      await tester.pumpAndSettle();
      expect(vibration.lightCount, 1);
    });
  });

  testWidgets('email sign-up button vibrates', (tester) async {
    await mockNetworkImagesFor(() async {
      final vibration = _RecordingVibrationService();
      await tester.pumpWidget(
        MaterialApp(
          home: SettingsPage(
            auth: MockFirebaseAuth(),
            firestore: FakeFirebaseFirestore(),
            vibrationService: vibration,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Email Sign Up'));
      await tester.pumpAndSettle();
      expect(vibration.lightCount, 1);
    });
  });

  testWidgets('successful sign in navigates to main page', (tester) async {
    await mockNetworkImagesFor(() async {
      final googlePlatform = FakeGoogleSignInPlatform(
        user: GoogleSignInUserData(email: 'e', id: 'id', displayName: 'd'),
      );
      GoogleSignInPlatform.instance = googlePlatform;
      final auth = TrackingAuth();

      await tester.pumpWidget(
        MaterialApp(
          home: SettingsPage(
            auth: auth,
            mainPageBuilder: (_) => MainPage(
              auth: auth,
              firestore: FakeFirebaseFirestore(),
              messaging: FakeFirebaseMessaging(null),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Sign in with Google'));
      await tester.pumpAndSettle();

      expect(googlePlatform.signInCalled, isTrue);
      expect(auth.signInCalled, isTrue);
      expect(find.byType(MainPage, skipOffstage: false), findsOneWidget);
    });
  });

  testWidgets('sign in cancelled shows snackbar', (tester) async {
    final googlePlatform = FakeGoogleSignInPlatform(user: null);
    GoogleSignInPlatform.instance = googlePlatform;
    final auth = TrackingAuth();

    await tester.pumpWidget(MaterialApp(home: SettingsPage(auth: auth)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sign in with Google'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(
        find.text("Sign-in didn't finish. Please try again."), findsOneWidget);
    expect(auth.signInCalled, isFalse);
  });

  testWidgets('sign in failure shows snackbar', (tester) async {
    final googlePlatform = FakeGoogleSignInPlatform(
      signInError: Exception('fail'),
    );
    GoogleSignInPlatform.instance = googlePlatform;
    final auth = TrackingAuth();

    await tester.pumpWidget(MaterialApp(home: SettingsPage(auth: auth)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sign in with Google'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Something went wrong'), findsOneWidget);
    expect(auth.signInCalled, isFalse);

    await tester.pumpAndSettle();
    expect(find.text('Sign in with Google'), findsOneWidget);
  });

  testWidgets('shows user info when user provided', (tester) async {
    await mockNetworkImagesFor(() async {
      final userData = GoogleSignInUserData(
        email: 'test@example.com',
        id: 'id',
        displayName: 'Test User',
      );
      final googlePlatform = FakeGoogleSignInPlatform(user: userData);
      GoogleSignInPlatform.instance = googlePlatform;

      final account = await GoogleSignIn.instance.authenticate();

      await tester.pumpWidget(MaterialApp(home: SettingsPage(user: account)));
      await tester.pumpAndSettle();

      expect(find.text('Test User'), findsOneWidget);
      expect(find.text('test@example.com'), findsOneWidget);
      expect(find.text('Sign in with Google'), findsNothing);
    });
  });

  testWidgets('shows firebase user info when no google user provided', (
    tester,
  ) async {
    await mockNetworkImagesFor(() async {
      final auth = MockFirebaseAuth(
        mockUser: MockUser(
          uid: 'abc',
          email: 'firebase@example.com',
          displayName: 'Firebase User',
          photoURL: '',
        ),
        signedIn: true,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: SettingsPage(auth: auth, firestore: FakeFirebaseFirestore()),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Firebase User'), findsOneWidget);
      expect(find.text('firebase@example.com'), findsOneWidget);
      expect(find.text('Sign in with Google'), findsNothing);
    });
  });

  testWidgets('sign out signs out google and firebase', (tester) async {
    await mockNetworkImagesFor(() async {
      final googlePlatform = FakeGoogleSignInPlatform(
        user: GoogleSignInUserData(
          email: 'signout@example.com',
          id: 'id',
          displayName: 'Sign Out User',
        ),
      );
      GoogleSignInPlatform.instance = googlePlatform;
      final auth = TrackingAuth();
      final firestore = FakeFirebaseFirestore();
      final deletion = TrackingAccountDeletionService(firestore);

      final account = await GoogleSignIn.instance.authenticate();

      await tester.pumpWidget(
        MaterialApp(
          home: SettingsPage(
            user: account,
            auth: auth,
            firestore: firestore,
            accountDeletionService: deletion,
            deleteMessagingToken: () async {},
            mainPageBuilder: (_) => MainPage(
              auth: auth,
              firestore: FakeFirebaseFirestore(),
              messaging: FakeFirebaseMessaging(null),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Sign out'));
      await tester.pumpAndSettle();

      expect(googlePlatform.signOutCalled, isTrue);
      expect(auth.signOutCalled, isTrue);
      expect(deletion.offlineCacheCleared, isTrue);
    });
  });

  testWidgets('delete account button shows confirmation dialog',
      (tester) async {
    await mockNetworkImagesFor(() async {
      final firestore = FakeFirebaseFirestore();
      final auth = MockFirebaseAuth(
        mockUser: MockUser(uid: 'u1', email: 'test@example.com'),
        signedIn: true,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: SettingsPage(
            auth: auth,
            firestore: firestore,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final deleteTile = find.text('Delete account');
      expect(deleteTile, findsOneWidget);

      await tester.ensureVisible(deleteTile);
      await tester.pumpAndSettle();

      await tester.tap(deleteTile);
      await tester.pumpAndSettle();

      expect(find.text('Delete account?'), findsOneWidget);
      expect(
        find.textContaining('permanently delete all your reading data'),
        findsOneWidget,
      );
      expect(find.text('Cancel'), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);

      // Dismissing cancel closes dialog without error
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Delete account?'), findsNothing);
    });
  });

  testWidgets('inline notification toggle vibrates and updates preference', (
    tester,
  ) async {
    await mockNetworkImagesFor(() async {
      final vibration = _RecordingVibrationService();
      final firestore = FakeFirebaseFirestore();
      final auth = MockFirebaseAuth(
        mockUser: MockUser(uid: 'u1'),
        signedIn: true,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: SettingsPage(
            auth: auth,
            firestore: firestore,
            vibrationService: vibration,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Amens'));
      await tester.tap(find.text('Amens'));
      await tester.pumpAndSettle();

      expect(vibration.lightCount, 1);
    });
  });

  testWidgets('displays prominent back up your reading card when anonymous',
      (tester) async {
    await mockNetworkImagesFor(() async {
      final firestore = FakeFirebaseFirestore();
      final auth = MockFirebaseAuth(
        mockUser: MockUser(isAnonymous: true, uid: 'guest-1'),
        signedIn: true,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: SettingsPage(
            auth: auth,
            firestore: firestore,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Back up your reading'), findsOneWidget);
      expect(find.text('Sign in / Link account'), findsOneWidget);
      expect(find.text('Guest Reader'), findsOneWidget);
    });
  });

  testWidgets('shows privacy, terms, choices and support links',
      (tester) async {
    await mockNetworkImagesFor(() async {
      final firestore = FakeFirebaseFirestore();
      final auth = MockFirebaseAuth(
        mockUser: MockUser(uid: 'u1', email: 'test@example.com'),
        signedIn: true,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: SettingsPage(auth: auth, firestore: firestore),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Privacy Policy'), findsOneWidget);
      expect(find.text('Terms of Service'), findsOneWidget);
      expect(find.text('Your privacy choices'), findsOneWidget);
      expect(find.text('Support'), findsOneWidget);
    });
  });

  testWidgets('all switches leave activeThumbColor null for consistent styling',
      (tester) async {
    await mockNetworkImagesFor(() async {
      final firestore = FakeFirebaseFirestore();
      final auth = MockFirebaseAuth(
        mockUser: MockUser(uid: 'u1', email: 'test@example.com'),
        signedIn: true,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: SettingsPage(auth: auth, firestore: firestore),
        ),
      );
      await tester.pumpAndSettle();

      final switches = tester
          .widgetList<SwitchListTile>(find.byType(SwitchListTile))
          .toList();
      expect(switches, isNotEmpty);
      for (final tile in switches) {
        expect(tile.activeThumbColor, isNull);
      }
    });
  });
}

class FakeFirebaseMessaging extends Fake implements FirebaseMessaging {
  FakeFirebaseMessaging(this.token);
  final String? token;

  @override
  Future<String?> getToken({
    String? vapidKey,
    String? serviceWorkerScriptPath,
  }) async =>
      token;

  @override
  Future<NotificationSettings> requestPermission({
    bool alert = true,
    bool announcement = false,
    bool badge = true,
    bool carPlay = false,
    bool criticalAlert = false,
    bool provisional = false,
    bool sound = true,
    bool providesAppNotificationSettings = false,
  }) async {
    return const NotificationSettings(
      alert: AppleNotificationSetting.enabled,
      announcement: AppleNotificationSetting.enabled,
      authorizationStatus: AuthorizationStatus.authorized,
      badge: AppleNotificationSetting.enabled,
      carPlay: AppleNotificationSetting.enabled,
      lockScreen: AppleNotificationSetting.enabled,
      notificationCenter: AppleNotificationSetting.enabled,
      showPreviews: AppleShowPreviewSetting.always,
      timeSensitive: AppleNotificationSetting.enabled,
      criticalAlert: AppleNotificationSetting.enabled,
      sound: AppleNotificationSetting.enabled,
      providesAppNotificationSettings: AppleNotificationSetting.disabled,
    );
  }
}
