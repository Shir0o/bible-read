import 'package:bible_read/pages/main_page.dart';
import 'package:bible_read/pages/settings_page.dart';
import 'package:bible_read/theme/app_theme.dart';
import 'package:bible_read/theme/breakpoints.dart';
import 'package:bible_read/widgets/app_menu_sheet.dart';
import 'package:bible_read/widgets/app_top_bar.dart';
import 'package:bible_read/widgets/check_in_calendar_button.dart';
import 'package:bible_read/pages/tear_check_in_page.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Messaging extends Fake implements FirebaseMessaging {
  @override
  Future<String?> getToken({
    String? vapidKey,
    String? serviceWorkerScriptPath,
  }) async =>
      null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();
  setUpAll(Firebase.initializeApp);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Breakpoints.debugWeb = true;
  });
  tearDown(() => Breakpoints.debugWeb = null);

  late List<String> addresses;

  Future<MainPageState> pumpShell(
    WidgetTester tester, {
    int initialIndex = 0,
    bool guest = false,
  }) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    addresses = [];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.navigation, (call) async {
      if (call.method == 'routeInformationUpdated') {
        addresses.add((call.arguments as Map)['uri'] as String);
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.navigation, null),
    );

    final firestore = FakeFirebaseFirestore();
    final now = DateTime.now();
    final today = '${now.year}-${'${now.month}'.padLeft(2, '0')}-'
        '${'${now.day}'.padLeft(2, '0')}';
    // Read already, so that the check-in does not open over the shell.
    await firestore.doc('users/u1/reading/$today').set({'read': true});
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.appTheme(AppTheme.designLightScheme),
        home: MainPage(
          initialIndex: initialIndex,
          auth: MockFirebaseAuth(
            signedIn: true,
            mockUser: MockUser(
              uid: 'u1',
              displayName: 'Sam Rivera',
              isAnonymous: guest,
            ),
          ),
          firestore: firestore,
          messaging: _Messaging(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return tester.state<MainPageState>(find.byType(MainPage));
  }

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  test('each tab has an address; anything else is Today', () {
    expect(MainPage.tabForPath('/'), 0);
    expect(MainPage.tabForPath('/circle'), 1);
    expect(MainPage.tabForPath('/path'), 2);
    expect(MainPage.tabForPath('/f/'), 0);
  });

  testWidgets('the address follows the tabs and back retraces them', (
    tester,
  ) async {
    final state = await pumpShell(tester);
    expect(addresses, everyElement('/'));

    await tester.tap(find.text('Path'));
    await tester.pumpAndSettle();
    expect(state.selectedIndex, 2);
    expect(addresses.last, '/path');

    await back(tester);
    expect(state.selectedIndex, 0);
    expect(addresses.last, '/');
  });

  testWidgets('screen readers find the top bar next to the page', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpShell(tester);
    expect(find.semantics.byLabel('Your account and settings'), findsOne);
    expect(find.semantics.byLabel('Circle'), findsOne);
    handle.dispose();
  });

  testWidgets('opens on the tab in the address', (tester) async {
    final state = await pumpShell(tester, initialIndex: 2);
    expect(state.selectedIndex, 2);
    expect(addresses.last, '/path');
  });

  testWidgets('a guest who opens /circle lands on Today', (tester) async {
    final state = await pumpShell(tester, initialIndex: 1, guest: true);
    expect(state.selectedIndex, 0);
    expect(addresses.last, '/');
  });

  testWidgets('pages open under the top bar; back or a tab closes them', (
    tester,
  ) async {
    final state = await pumpShell(tester);

    Future<void> openSettings() async {
      AppMenuSheet.openSettings(
        tester.element(find.byType(PageView)),
        vibrationService: state.vibrationService,
        auth: state.widget.auth,
        firestore: state.widget.firestore,
      ).ignore();
      await tester.pumpAndSettle();
      expect(find.byType(SettingsPage), findsOneWidget);
      expect(find.byType(AppTopBar), findsOneWidget);
    }

    await openSettings();
    await back(tester);
    expect(find.byType(SettingsPage), findsNothing);
    expect(state.selectedIndex, 0);

    await openSettings();
    await tester.tap(find.text('Today').first);
    await tester.pumpAndSettle();
    expect(find.byType(SettingsPage), findsNothing);
  });

  testWidgets('the calendar button opens the check-in over the whole window', (
    tester,
  ) async {
    await pumpShell(tester);
    final button = tester.widget<CheckInCalendarButton>(
      find.byType(CheckInCalendarButton),
    );
    expect(button.done, isTrue);

    await tester.tap(find.byType(CheckInCalendarButton));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(TearCheckInPage), findsOneWidget);
    expect(find.byType(AppTopBar), findsNothing);
  });
}
