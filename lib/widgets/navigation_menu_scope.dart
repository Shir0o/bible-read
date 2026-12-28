import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/vibration_service.dart';
import '../theme/breakpoints.dart';
import 'app_menu_sheet.dart';

/// Provides access to the shared navigation menu so descendants can show it.
class NavigationMenuScope extends InheritedWidget {
  const NavigationMenuScope({
    super.key,
    required super.child,
    required this.onNavigate,
    this.vibrationService = const VibrationService(),
    this.auth,
    this.firestore,
  });

  /// Invoked when a menu item is selected.
  final ValueChanged<int> onNavigate;

  /// Vibration service used when opening or interacting with the menu.
  final VibrationService vibrationService;

  /// Auth instance used for navigation items.
  final FirebaseAuth? auth;

  /// Firestore instance used for navigation items.
  final FirebaseFirestore? firestore;

  /// Retrieves the nearest [NavigationMenuScope] above [context], if any.
  static NavigationMenuScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<NavigationMenuScope>();
  }

  /// Retrieves the nearest [NavigationMenuScope] above [context].
  static NavigationMenuScope of(BuildContext context) {
    final scope = maybeOf(context);
    if (scope == null) {
      throw FlutterError('NavigationMenuScope not found in widget tree.');
    }
    return scope;
  }

  /// Displays the shared navigation menu using a modal bottom sheet. The web
  /// goes straight to Settings, the menu's only entry.
  Future<void> showMenu(BuildContext context) {
    if (Breakpoints.web) {
      return AppMenuSheet.openSettings(
        context,
        vibrationService: vibrationService,
        auth: auth,
        firestore: firestore,
      );
    }
    return AppMenuSheet.show(
      context: context,
      vibrationService: vibrationService,
      auth: auth,
      firestore: firestore,
    );
  }

  @override
  bool updateShouldNotify(NavigationMenuScope oldWidget) {
    return onNavigate != oldWidget.onNavigate ||
        vibrationService != oldWidget.vibrationService ||
        auth != oldWidget.auth ||
        firestore != oldWidget.firestore;
  }
}
