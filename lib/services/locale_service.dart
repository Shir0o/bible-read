import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/l10n.dart';

/// The reader's own language choice, kept on this device.
///
/// [locale] is `null` until a choice is made, which means "follow the browser
/// or phone". `MyApp` listens to it, so a change applies at once.
class LocaleService {
  LocaleService._();

  static const String _prefKey = 'app.languageCode';

  static final ValueNotifier<Locale?> locale = ValueNotifier<Locale?>(null);

  /// Restores the saved choice. Call once at startup.
  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final code = prefs.getString(_prefKey);
    locale.value = AppLocalizations.supportedLocales
        .where((l) => l.languageCode == code)
        .firstOrNull;
  }

  /// Applies and saves [choice]; `null` goes back to the browser's language.
  static Future<void> set(Locale? choice) async {
    locale.value = choice;
    final prefs = await SharedPreferences.getInstance();
    if (choice == null) {
      await prefs.remove(_prefKey);
    } else {
      await prefs.setString(_prefKey, choice.languageCode);
    }
  }
}
