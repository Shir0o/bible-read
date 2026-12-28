import 'dart:async';
import 'dart:convert';

import 'package:app_links/app_links.dart';
import 'package:bible_read/pages/join_by_code_page.dart';
import 'package:bible_read/pages/main_page.dart';
import 'package:bible_read/services/join_code_service.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'firebase_options.dart';
import 'l10n/l10n.dart';
import 'services/account_deletion_service.dart';
import 'services/error_logger.dart';
import 'services/google_sign_in_factory.dart';
import 'services/locale_service.dart';
import 'services/private_user_data_service.dart';
import 'services/reminder_service.dart';
import 'theme/app_theme.dart';

// Global flag to skip messaging setup, useful for integration tests to avoid
// system permission dialogs that block the UI.
bool skipMessagingSetup = false;

const int _maxAppCheckErrorChars = 500;
const int _maxAppCheckStackChars = 1000;

final RegExp _emailPattern = RegExp(
  r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}',
);
final RegExp _urlPattern = RegExp(
  r'\bhttps?://[^\s]+',
  caseSensitive: false,
);
final RegExp _bearerPattern = RegExp(
  r'\bBearer\s+[A-Za-z0-9._~+/=-]+',
  caseSensitive: false,
);
final RegExp _jwtPattern = RegExp(
  r'\beyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\b',
);
final RegExp _sensitiveParamPattern = RegExp(
  r'''\b(token|id_token|access_token|refresh_token|api[_-]?key|secret|password|auth|authorization)\b\s*[:=]\s*[^\s&,;]+''',
  caseSensitive: false,
);
final RegExp _longTokenPattern = RegExp(r'\b[A-Za-z0-9_-]{32,}\b');

String _redactAppCheckText(String input) {
  return input
      .replaceAll(_urlPattern, '[redacted-url]')
      .replaceAll(_emailPattern, '[redacted-email]')
      .replaceAll(_bearerPattern, 'Bearer [redacted-token]')
      .replaceAll(_jwtPattern, '[redacted-token]')
      .replaceAllMapped(
        _sensitiveParamPattern,
        (match) => '${match[1]}=[redacted-token]',
      )
      .replaceAll(_longTokenPattern, '[redacted-token]');
}

String _truncateAppCheckText(String input, int maxChars) {
  if (input.length <= maxChars) return input;
  return '${input.substring(0, maxChars - 3)}...';
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Log whether the app is running in debug mode.
  debugPrint('kDebugMode: $kDebugMode');

  // Android's FirebaseInitProvider initializes [DEFAULT] natively before Dart
  // runs. firebase_core then throws [core/duplicate-app]; catch it
  // and fall back to the existing native app.
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } on FirebaseException catch (e) {
    if (e.code != 'duplicate-app') rethrow;
  }
  await AccountDeletionService.clearPendingPersistenceIfNeeded(
    FirebaseFirestore.instance,
  );
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: true,
    cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
    // Lets several browser tabs share the offline cache (web only).
    webPersistentTabManager: WebPersistentMultipleTabManager(),
  );
  bool appCheckFailed = false;
  try {
    if (kIsWeb) {
      final provider = webAppCheckProvider();
      if (provider != null) {
        await FirebaseAppCheck.instance
            .activate(providerWeb: provider)
            .timeout(const Duration(seconds: 4));
      }
    } else if (kDebugMode) {
      await FirebaseAppCheck.instance.activate(
        providerAndroid: AndroidDebugProvider(),
        providerApple: AppleDebugProvider(),
      );
      // Try to get token to trigger debug token print in logs
      try {
        final token = await FirebaseAppCheck.instance.getToken();
        debugPrint('Firebase App Check debug token: $token');
      } catch (e) {
        debugPrint('AppCheck getToken failed (normal for simulators): $e');
        debugPrint(
          'TIP: If using an emulator, you may need to add a Debug Token in the Firebase Console under App Check.',
        );
      }
    } else {
      await FirebaseAppCheck.instance
          .activate(
            providerAndroid: AndroidPlayIntegrityProvider(),
            providerApple: AppleAppAttestProvider(),
          )
          .timeout(const Duration(seconds: 4));
    }
  } catch (e, st) {
    if (kDebugMode) {
      debugPrint('AppCheck activation failed (non-fatal in debug): $e\n$st');
    } else {
      ErrorLogger.log(e, st);
      try {
        final errorText = _truncateAppCheckText(
          _redactAppCheckText('${e.runtimeType}: $e'),
          _maxAppCheckErrorChars,
        );
        final stackText = _truncateAppCheckText(
          _redactAppCheckText(st.toString()),
          _maxAppCheckStackChars,
        );
        await FirebaseFirestore.instance.collection('app_check_errors').add({
          'timestamp': Timestamp.now(),
          'error': errorText,
          'stack': stackText,
          'platform': defaultTargetPlatform.toString(),
        });
      } catch (firestoreError, st) {
        ErrorLogger.log(firestoreError, st);
      }
      appCheckFailed = true;
    }
  }
  // Crashlytics has no web support.
  if (!kIsWeb) {
    await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(
      !kDebugMode,
    );
  }
  await LocaleService.load();

  unawaited(
    initializeGoogleSignIn().catchError((Object error, StackTrace st) {
      if (kDebugMode) {
        debugPrint('Google Sign-In init failed: $error');
      }
      ErrorLogger.log(error, st);
    }),
  );

  FlutterError.onError = (details) {
    if (kDebugMode) {
      FlutterError.dumpErrorToConsole(details);
    }
    ErrorLogger.logFatal(details.exception, details.stack);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    ErrorLogger.logFatal(error, stack);
    return true;
  };

  if (!skipMessagingSetup) {
    unawaited(
      // No push on the web yet: it needs a service worker and a VAPID key, and
      // asking for permission without them would only annoy people.
      (kIsWeb ? _syncPrivateDataOnSignIn() : _setupMessaging())
          .catchError((Object error, StackTrace st) {
        if (kDebugMode) {
          debugPrint('Messaging setup failed: $error');
        }
        ErrorLogger.log(error, st);
      }),
    );
    unawaited(
      _setupIncomingLinks().catchError((Object error, StackTrace st) {
        if (kDebugMode) {
          debugPrint('Incoming link setup failed: $error');
        }
        ErrorLogger.log(error, st);
      }),
    );
  }
  if (kIsWeb) {
    useWebUrls();
    // Without this, screen readers must first find a hidden "enable
    // accessibility" button.
    SemanticsBinding.instance.ensureSemantics();
  }
  runApp(MyApp(appCheckFailed: appCheckFailed));
}

/// Uses plain paths such as `/circle` for web addresses. The part after `#` is
/// kept: it carries the code of an invite link. Call before `runApp`.
void useWebUrls() => setUrlStrategy(
      PathUrlStrategy(BrowserPlatformLocation(), true),
    );

/// The App Check provider for the web, or `null` when the build carries no
/// reCAPTCHA Enterprise key (`--dart-define=RECAPTCHA_SITE_KEY=...`), in which
/// case App Check is left off.
@visibleForTesting
WebProvider? webAppCheckProvider({
  String siteKey = const String.fromEnvironment('RECAPTCHA_SITE_KEY'),
}) =>
    siteKey.isEmpty ? null : ReCaptchaEnterpriseProvider(siteKey);

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>();

class NotificationNavigator {
  final FirebaseAuth auth;
  final FirebaseFirestore firestore;

  NotificationNavigator({FirebaseAuth? auth, FirebaseFirestore? firestore})
      : auth = auth ?? FirebaseAuth.instance,
        firestore = firestore ?? FirebaseFirestore.instance;

  Future<void> handleMessage(RemoteMessage message) async {
    if (message.data.isEmpty) return;
    await navigateForData(message.data);
  }

  Future<void> handlePayload(String? payload) async {
    if (payload == null || payload.isEmpty) return;
    try {
      final decoded = jsonDecode(payload);
      if (decoded is Map) {
        final normalized = <String, dynamic>{};
        decoded.forEach((key, value) {
          if (value != null) {
            normalized['$key'] = value.toString();
          }
        });
        await navigateForData(normalized);
      }
    } catch (error, stackTrace) {
      if (kDebugMode) {
        debugPrint('Failed to handle notification payload: $error');
      }
      await ErrorLogger.log(error, stackTrace);
    }
  }

  Future<void> navigateForData(Map<String, dynamic> data) async {
    final navigator = _rootNavigatorKey.currentState;
    if (navigator == null) {
      if (kDebugMode) {
        debugPrint('Navigator not ready for notification tap.');
      }
      return;
    }

    final type = data['type']?.toString();
    if (type == null) {
      if (kDebugMode) {
        debugPrint('Notification payload missing type.');
      }
      return;
    }

    switch (type) {
      default:
        if (kDebugMode) {
          debugPrint('Unhandled notification type: $type');
        }
        break;
    }
  }
}

// Global instance for convenience, can be overridden in tests.
NotificationNavigator notificationNavigator = NotificationNavigator();

/// Routes an incoming invite link to [JoinByCodePage]. A link that arrives
/// while signed out, or before the navigator is ready, is held until sign-in
/// so the invite is not lost.
class IncomingLinkHandler {
  final FirebaseAuth auth;
  final GlobalKey<NavigatorState> navigatorKey;
  final Widget Function(String code) pageBuilder;

  /// The held code; the website shows it to a signed-out visitor.
  final ValueNotifier<String?> heldCode = ValueNotifier<String?>(null);

  IncomingLinkHandler({
    FirebaseAuth? auth,
    GlobalKey<NavigatorState>? navigatorKey,
    Widget Function(String code)? pageBuilder,
  })  : auth = auth ?? FirebaseAuth.instance,
        navigatorKey = navigatorKey ?? _rootNavigatorKey,
        pageBuilder = pageBuilder ?? _defaultInvitePage;

  static Widget _defaultInvitePage(String code) {
    return JoinByCodePage(initialCode: code);
  }

  /// Reads an invite out of [uri] and opens the confirm screen, or holds it
  /// until the reader is signed in.
  Future<void> handleUri(Uri uri) async {
    final code = JoinCodeService.codeFromUri(uri);
    if (code == null) return;
    if (auth.currentUser == null) {
      heldCode.value = code;
      return;
    }
    _show(code);
  }

  /// Shows a held invite once a reader has signed in.
  void onSignedIn() {
    final code = heldCode.value;
    if (code == null) return;
    heldCode.value = null;
    _show(code);
  }

  void _show(String code) {
    final navigator = navigatorKey.currentState;
    if (navigator == null) {
      heldCode.value = code;
      return;
    }
    unawaited(
      navigator.push(
        MaterialPageRoute<void>(builder: (_) => pageBuilder(code)),
      ),
    );
  }
}

// Global instance for convenience, can be overridden in tests.
IncomingLinkHandler incomingLinkHandler = IncomingLinkHandler();

Future<void> _setupIncomingLinks() async {
  // On the web the link is known at once, before there is a navigator to open
  // it with.
  if (kIsWeb) await WidgetsBinding.instance.waitUntilFirstFrameRasterized;

  // Drain a held invite when the reader signs in (story 4).
  FirebaseAuth.instance.authStateChanges().listen((user) {
    if (user != null) incomingLinkHandler.onSignedIn();
  });

  // The stream replays links received before the first listen, including a
  // cold-start link, so one subscription covers every case.
  AppLinks().uriLinkStream.listen(
        (uri) => unawaited(incomingLinkHandler.handleUri(uri)),
        onError: (Object e, StackTrace st) => unawaited(ErrorLogger.log(e, st)),
      );
}

Future<void> _setupMessaging() async {
  final messaging = FirebaseMessaging.instance;
  unawaited(
    messaging.requestPermission().catchError((e) {
      if (kDebugMode) {
        debugPrint('Permission request failed: $e');
      }
      return const NotificationSettings(
        alert: AppleNotificationSetting.disabled,
        announcement: AppleNotificationSetting.disabled,
        authorizationStatus: AuthorizationStatus.notDetermined,
        badge: AppleNotificationSetting.disabled,
        carPlay: AppleNotificationSetting.disabled,
        lockScreen: AppleNotificationSetting.disabled,
        notificationCenter: AppleNotificationSetting.disabled,
        showPreviews: AppleShowPreviewSetting.never,
        sound: AppleNotificationSetting.disabled,
        timeSensitive: AppleNotificationSetting.disabled,
        criticalAlert: AppleNotificationSetting.disabled,
        providesAppNotificationSettings: AppleNotificationSetting.disabled,
      );
    }),
  );

  await ReminderService().init(
    onDidReceiveNotificationResponse: (response) async {
      await notificationNavigator.handlePayload(response.payload);
    },
  );

  final notificationLaunchDetails = await ReminderService()
      .flutterLocalNotificationsPlugin
      .getNotificationAppLaunchDetails();
  final launchPayload =
      notificationLaunchDetails?.notificationResponse?.payload;
  if ((notificationLaunchDetails?.didNotificationLaunchApp ?? false) &&
      launchPayload != null &&
      launchPayload.isNotEmpty) {
    final binding = WidgetsBinding.instance;
    binding.addPostFrameCallback((_) {
      unawaited(notificationNavigator.handlePayload(launchPayload));
    });
  }

  FirebaseMessaging.onMessage.listen((message) async {
    final notification = message.notification;
    if (notification != null) {
      final payload = message.data.isEmpty ? null : jsonEncode(message.data);
      await ReminderService().flutterLocalNotificationsPlugin.show(
            id: notification.hashCode,
            title: notification.title,
            body: notification.body,
            notificationDetails: NotificationDetails(
              android: AndroidNotificationDetails(
                'default_channel',
                deviceL10n().mainNotificationChannelName,
                importance: Importance.defaultImportance,
              ),
              iOS: const DarwinNotificationDetails(),
            ),
            payload: payload,
          );
    }
  });

  FirebaseMessaging.onMessageOpenedApp.listen(
    notificationNavigator.handleMessage,
  );

  final initialMessage = await FirebaseMessaging.instance.getInitialMessage();
  if (initialMessage != null) {
    final binding = WidgetsBinding.instance;
    binding.addPostFrameCallback((_) {
      unawaited(notificationNavigator.handleMessage(initialMessage));
    });
  }

  await _syncPrivateDataOnSignIn(messaging);
}

/// Keeps the signed-in reader's private data current: migrates old fields and
/// saves the time zone, plus the push token when [messaging] is given.
Future<void> _syncPrivateDataOnSignIn([FirebaseMessaging? messaging]) async {
  FirebaseAuth.instance.authStateChanges().listen((user) async {
    if (user != null) {
      final privateData =
          PrivateUserDataService(firestore: FirebaseFirestore.instance);
      try {
        await privateData.migrateLegacyFields(user.uid);
      } catch (e, st) {
        ErrorLogger.log(e, st);
      }
      // ignore: deprecated_member_use
      final token = await messaging?.getToken();
      if (token != null) {
        await privateData.saveFcmToken(user.uid, token);
      }
      try {
        final tz = await FlutterTimezone.getLocalTimezone();
        await privateData.saveTimeZone(user.uid, tz.identifier);
      } catch (e, st) {
        ErrorLogger.log(e, st);
      }
      try {
        await privateData.saveLanguage(user.uid, deviceL10n().localeName);
      } catch (e, st) {
        ErrorLogger.log(e, st);
      }
    }
  });
}

class MyApp extends StatelessWidget {
  final bool appCheckFailed;
  final FirebaseFirestore? firestore;
  final FirebaseAuth? auth;
  final FirebaseMessaging? messaging;

  const MyApp({
    super.key,
    required this.appCheckFailed,
    this.firestore,
    this.auth,
    this.messaging,
  });

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    // Use the Bible Read design palette (warm paper / deep aubergine), ignoring
    // system/wallpaper dynamic color.
    const lightScheme = AppTheme.designLightScheme;
    const darkScheme = AppTheme.designDarkScheme;

    return ValueListenableBuilder<Locale?>(
      valueListenable: LocaleService.locale,
      builder: (context, locale, _) => MaterialApp(
        onGenerateTitle: (context) =>
            kIsWeb ? 'Bible Read' : context.l10n.appTitle,
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: _platformTheme(AppTheme.appTheme(lightScheme)),
        darkTheme: _platformTheme(AppTheme.appTheme(darkScheme)),
        themeMode: ThemeMode.system,
        navigatorKey: _rootNavigatorKey,
        home: kIsWeb ? null : _mainPage(),
        onGenerateInitialRoutes: kIsWeb ? _webInitialRoutes : null,
        onGenerateRoute: kIsWeb ? (_) => null : null,
      ),
    );
  }

  Widget _mainPage({int initialIndex = 0}) => MainPage(
        appCheckFailed: appCheckFailed,
        firestore: firestore,
        auth: auth,
        messaging: messaging,
        initialIndex: initialIndex,
      );

  /// The address the app was opened with, before any of its own changes to it.
  static final Uri _startUrl = Uri.base;

  /// One route whatever the URL: [MainPage] opens on the URL's tab, and an
  /// invite link is opened on top of it by [IncomingLinkHandler]. The route
  /// keeps the full URL as its name so an invite survives a reload while the
  /// reader is still signed out.
  List<Route<dynamic>> _webInitialRoutes(String _) {
    return [
      MaterialPageRoute<void>(
        settings: RouteSettings(
          name: _startUrl.toString().substring(_startUrl.origin.length),
        ),
        builder: (_) =>
            _mainPage(initialIndex: MainPage.tabForPath(_startUrl.path)),
      ),
    ];
  }

  /// The web fades between pages, which suits a page changing under a fixed
  /// top bar, and shows keyboard focus more strongly.
  static ThemeData _platformTheme(ThemeData theme) {
    if (!kIsWeb) return theme;
    return theme.copyWith(
      focusColor: theme.colorScheme.primary.withValues(alpha: 0.24),
      pageTransitionsTheme: PageTransitionsTheme(
        builders: {
          for (final platform in TargetPlatform.values)
            platform: const _FadeTransitionsBuilder(),
        },
      ),
    );
  }
}

class _FadeTransitionsBuilder extends PageTransitionsBuilder {
  const _FadeTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) =>
      FadeTransition(opacity: animation, child: child);
}
