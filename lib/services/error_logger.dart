import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';

/// Logs errors to Firebase Crashlytics.
class ErrorLogger {
  ErrorLogger._();

  /// Crashlytics instance used by [log].
  ///
  /// This is exposed for testing so a mock can be injected. The instance is
  /// created lazily so tests that do not initialise Firebase can still import
  /// this file without throwing a `[core/no-app]` exception.
  @visibleForTesting
  static FirebaseCrashlytics? crashlytics;

  /// Whether to silence all logs. Useful for preventing side effects in tests.
  @visibleForTesting
  static bool muteForTest = false;

  static FirebaseCrashlytics _ensureCrashlytics() =>
      crashlytics ??= FirebaseCrashlytics.instance;

  static final _emailPattern = RegExp(
    r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}',
  );
  static final _authTokenPattern = RegExp(
    r'\b(?:Bearer|Basic)\s+[A-Za-z0-9._~+/=-]+',
    caseSensitive: false,
  );

  /// Redacts email addresses and Bearer/Basic auth tokens from [text].
  @visibleForTesting
  static String redact(String text) => text
      .replaceAll(_emailPattern, '[email]')
      .replaceAll(_authTokenPattern, '[token]');

  /// Records [error] and optional [stack] to Crashlytics as a non-fatal.
  static Future<void> log(Object error, [StackTrace? stack]) =>
      _record(error, stack, fatal: false);

  /// Records an uncaught [error] as fatal, so it shows under Crashes in the
  /// Crashlytics dashboard and triggers the default new-issue alerts.
  static Future<void> logFatal(Object error, [StackTrace? stack]) =>
      _record(error, stack, fatal: true);

  static Future<void> _record(
    Object error,
    StackTrace? stack, {
    required bool fatal,
  }) async {
    if (muteForTest) return;

    final errorString = error.toString();
    final redactedErrorString = redact(errorString);
    final hasSensitiveData = redactedErrorString != errorString;

    // Filter out network-related noise that doesn't represent app bugs.
    if (errorString.contains('Failed to load font') ||
        errorString.contains('HTTP request failed, statusCode: 504') ||
        errorString.contains('HandshakeException') ||
        errorString.contains('SocketException')) {
      if (kDebugMode) {
        debugPrint('ErrorLogger (Filtered): $error');
      }
      return;
    }

    if (kDebugMode) {
      debugPrint('ErrorLogger: $redactedErrorString\n${redact('$stack')}');
    }

    // Crashlytics has no web support; the browser console is all there is.
    if (kIsWeb) {
      if (!kDebugMode) {
        debugPrint('ErrorLogger: $redactedErrorString\n${redact('$stack')}');
      }
      return;
    }

    // In tests, we want to avoid side effects from uninitialized Firebase apps.
    try {
      if (Firebase.apps.isEmpty && crashlytics == null) return;

      final instance = _ensureCrashlytics();
      final errorToRecord = hasSensitiveData
          ? '[${error.runtimeType}] $redactedErrorString'
          : error;
      await instance.recordError(errorToRecord, stack, fatal: fatal);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('ErrorLogger failed to record error: ${redact('$e')}');
      }
    }
  }

  /// Resets the internal state for testing.
  @visibleForTesting
  static void resetForTest() {
    crashlytics = null;
    muteForTest = false;
  }
}
