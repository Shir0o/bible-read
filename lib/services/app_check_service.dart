import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';

/// The server refused a call because it could not verify this app.
class AppCheckRefusedException implements Exception {
  const AppCheckRefusedException();

  @override
  String toString() => 'AppCheckRefusedException';
}

/// The App Check provider for the web, or `null` when the build carries no
/// reCAPTCHA Enterprise key (`--dart-define=RECAPTCHA_SITE_KEY=...`), in which
/// case App Check is left off.
WebProvider? webAppCheckProvider({
  String siteKey = const String.fromEnvironment('RECAPTCHA_SITE_KEY'),
}) =>
    siteKey.isEmpty ? null : ReCaptchaEnterpriseProvider(siteKey);

/// Starts Firebase App Check without ever keeping the reader out of the app.
///
/// The server enforces App Check, so a device that can't be verified is refused
/// there. Here a slow or failed start is retried in the background, and
/// [guard] gives a refused call one fresh attempt.
class AppCheckService {
  AppCheckService({
    Future<void> Function()? activate,
    Future<void> Function()? refreshToken,
    this.timeout = const Duration(seconds: 4),
    this.retryDelays = const [
      Duration(seconds: 5),
      Duration(seconds: 30),
      Duration(minutes: 2),
      Duration(minutes: 10),
    ],
  })  : _activate = activate ?? _activatePlatformProvider,
        _refreshToken = refreshToken ?? _refreshPlatformToken;

  /// Shared instance, replaceable in tests.
  static AppCheckService instance = AppCheckService();

  final Future<void> Function() _activate;
  final Future<void> Function() _refreshToken;

  /// How long one attempt may hold up its caller.
  final Duration timeout;

  /// Waits before each background attempt after a failed [start].
  final List<Duration> retryDelays;

  bool _active = false;

  /// Whether App Check has started in this session.
  bool get isActive => _active;

  /// Tries to start App Check and returns within [timeout] either way. After a
  /// failure, reports it once through [onFailure] and retries in the
  /// background.
  Future<void> start({
    void Function(Object error, StackTrace stack)? onFailure,
  }) async {
    try {
      await _attempt();
    } catch (e, st) {
      onFailure?.call(e, st);
      unawaited(_retryInBackground());
    }
  }

  /// Runs [call], which reaches a function that enforces App Check. If the
  /// server refuses it, restarts App Check, gets a new token and runs [call]
  /// once more. A refused call never ran on the server, so repeating is safe.
  Future<T> guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on FirebaseFunctionsException catch (e) {
      if (!_isRefusal(e)) rethrow;
    }
    try {
      if (!_active) await _attempt();
      await _refreshToken().timeout(timeout);
    } catch (e) {
      debugPrint('App Check refresh failed: ${e.runtimeType}');
    }
    try {
      return await call();
    } on FirebaseFunctionsException catch (e, st) {
      if (!_isRefusal(e)) rethrow;
      Error.throwWithStackTrace(const AppCheckRefusedException(), st);
    }
  }

  /// Enforced callables answer a missing or invalid App Check token with
  /// `unauthenticated`.
  static bool _isRefusal(FirebaseFunctionsException e) =>
      e.code == 'unauthenticated';

  Future<void> _retryInBackground() async {
    for (final delay in retryDelays) {
      await Future<void>.delayed(delay);
      if (_active) return;
      try {
        await _attempt();
        return;
      } catch (_) {
        // Already reported by [start]; the next delay tries again.
      }
    }
  }

  // The log lines are read by scripts/android_launch_check.sh.
  Future<void> _attempt() async {
    try {
      // An attempt that finishes after the timeout still counts.
      await _activate().then((_) {
        _active = true;
        debugPrint('App Check activated');
      }).timeout(timeout);
    } catch (e) {
      debugPrint('App Check activation failed: ${e.runtimeType}');
      rethrow;
    }
  }

  static Future<void> _activatePlatformProvider() {
    if (kIsWeb) {
      final provider = webAppCheckProvider();
      if (provider == null) throw StateError('No reCAPTCHA site key');
      return FirebaseAppCheck.instance.activate(providerWeb: provider);
    }
    if (kDebugMode) {
      return FirebaseAppCheck.instance.activate(
        providerAndroid: AndroidDebugProvider(),
        providerApple: AppleDebugProvider(),
      );
    }
    return FirebaseAppCheck.instance.activate(
      providerAndroid: AndroidPlayIntegrityProvider(),
      providerApple: AppleAppAttestProvider(),
    );
  }

  static Future<void> _refreshPlatformToken() =>
      FirebaseAppCheck.instance.getToken(true);
}
