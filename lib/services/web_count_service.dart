import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/breakpoints.dart';
import 'app_check_service.dart';
import 'browser_privacy_stub.dart'
    if (dart.library.js_interop) 'browser_privacy_web.dart';

/// The website's daily totals. The names match `functions/web-counts.js`.
enum WebCount { visits, inviteVisits, guestStarts, accounts }

/// Adds to the website's anonymous daily totals: how many visitors came, and
/// how many started reading or created an account. Nothing about the visitor
/// is sent, and nothing at all when the browser asks not to be tracked. Does
/// nothing in the phone apps, and never blocks or throws into the UI.
class WebCountService {
  WebCountService({
    Future<void> Function(String count)? send,
    bool Function()? asksNotToBeTracked,
    DateTime Function()? now,
  })  : _send = send ?? _callFunction,
        _asksNotToBeTracked = asksNotToBeTracked ?? browserAsksNotToBeTracked,
        _now = now ?? DateTime.now;

  /// Shared instance, replaceable in tests.
  static WebCountService instance = WebCountService();

  final Future<void> Function(String count) _send;
  final bool Function() _asksNotToBeTracked;
  final DateTime Function() _now;

  static Future<void> _callFunction(String count) =>
      AppCheckService.instance.guard(
        () => FirebaseFunctions.instanceFor(region: 'us-central1')
            .httpsCallable('recordWebCount')
            .call<void>({'count': count}),
      );

  Future<void> add(WebCount count) async {
    if (!Breakpoints.web || _asksNotToBeTracked()) return;
    try {
      await _send(count.name);
    } catch (e) {
      debugPrint('Website count failed: ${e.runtimeType}');
    }
  }

  /// Adds one at most once a day from this browser, which keeps only the date.
  Future<void> addOncePerDay(WebCount count) async {
    if (!Breakpoints.web || _asksNotToBeTracked()) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = 'web_count_${count.name}';
      final today = _now().toUtc().toIso8601String().substring(0, 10);
      if (prefs.getString(key) == today) return;
      await prefs.setString(key, today);
    } catch (e) {
      debugPrint('Website count failed: ${e.runtimeType}');
      return;
    }
    await add(count);
  }

  /// Counts accounts created in this browser, whichever way: a new account, or
  /// one made by a guest, who keeps their uid.
  StreamSubscription<User?> watchAccounts(FirebaseAuth auth) {
    // The first event is whoever was already signed in.
    var restored = false;
    String? lastUid;
    var lastWasGuest = false;
    // Linking an account to a guest reports a new ID token, not a new user.
    return auth.idTokenChanges().listen((user) {
      final created = user != null &&
          !user.isAnonymous &&
          (user.uid == lastUid ? lastWasGuest : _justCreated(user));
      if (restored && created) unawaited(add(WebCount.accounts));
      restored = true;
      lastUid = user?.uid;
      lastWasGuest = user?.isAnonymous ?? false;
    });
  }

  static bool _justCreated(User user) {
    final created = user.metadata.creationTime;
    final signedIn = user.metadata.lastSignInTime;
    return created != null &&
        signedIn != null &&
        signedIn.difference(created).abs() < const Duration(seconds: 10);
  }
}
