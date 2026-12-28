import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:vibration/vibration.dart';

import 'error_logger.dart';
import 'notification_preferences_service.dart';

/// Provides simple haptic feedback helpers.
class VibrationService {
  /// Firebase auth instance used to identify the current user.
  final FirebaseAuth? auth;

  /// Service used to read vibration preferences.
  final NotificationPreferencesService? prefsService;

  /// Creates a [VibrationService].
  const VibrationService({this.auth, this.prefsService});

  /// Loads the signed-in user's vibration preference so the first tap does not
  /// have to wait for Firestore.
  Future<void> warmUp() async {
    try {
      final authInstance = auth ?? FirebaseAuth.instance;
      final user = authInstance.currentUser;
      if (user == null) return;
      await (prefsService ?? NotificationPreferencesService())
          .fetchVibrationEnabled(user.uid);
    } catch (e, st) {
      try {
        await ErrorLogger.log(e, st);
      } catch (_) {}
    }
  }

  /// Trigger a standard tap vibration.
  Future<void> tap() => lightImpact();

  /// Trigger a light impact vibration.
  Future<void> lightImpact() => _vibrate(20);

  /// Trigger a medium impact vibration.
  Future<void> mediumImpact() => _vibrate(40);

  /// Trigger a heavy impact vibration.
  Future<void> heavyImpact() => _vibrate(80);

  Future<void> _vibrate(int duration) async {
    try {
      FirebaseAuth? authInstance;
      try {
        authInstance = auth ?? FirebaseAuth.instance;
      } catch (_) {
        _fire(duration);
        return;
      }

      final user = authInstance.currentUser;
      if (user == null) {
        _fire(duration);
        return;
      }

      final injectedPrefs = prefsService;
      if (injectedPrefs != null) {
        final enabled = injectedPrefs.cachedVibrationEnabled(user.uid) ??
            await injectedPrefs.fetchVibrationEnabled(user.uid);
        if (!enabled) return;
      } else {
        final enabled =
            NotificationPreferencesService.cachedVibrationEnabledFor(user.uid);
        if (enabled == false) return;
        if (enabled == null) {
          // First tap before warm-up: vibrate now and load the preference in
          // the background so later taps stay in sync with the press.
          unawaited(_primePreference(user.uid));
        }
      }

      _fire(duration);
    } catch (e, st) {
      try {
        await ErrorLogger.log(e, st);
      } catch (_) {}
    }
  }

  Future<void> _primePreference(String uid) async {
    try {
      await NotificationPreferencesService().fetchVibrationEnabled(uid);
    } catch (e, st) {
      try {
        await ErrorLogger.log(e, st);
      } catch (_) {}
    }
  }

  void _fire(int duration) {
    // The plugin has no web version.
    if (kIsWeb) return;
    unawaited(_fireAndLog(duration));
  }

  Future<void> _fireAndLog(int duration) async {
    try {
      await Vibration.vibrate(duration: duration);
    } catch (e, st) {
      try {
        await ErrorLogger.log(e, st);
      } catch (_) {}
    }
  }
}
