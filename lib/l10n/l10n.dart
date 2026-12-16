import 'package:flutter/widgets.dart';

import 'app_localizations.dart';

export 'app_localizations.dart';

/// Shorthand for the app's translated strings.
///
/// Falls back to English when no [AppLocalizations] is in the tree, so
/// widgets still render when pumped without the app's localization delegates
/// (as most widget tests do).
extension AppLocalizationsX on BuildContext {
  AppLocalizations get l10n =>
      AppLocalizations.of(this) ?? lookupAppLocalizations(const Locale('en'));
}

/// Translated strings for the device's language, for code that runs without
/// a [BuildContext] (local notifications, background services). Falls back
/// to English for unsupported languages.
AppLocalizations deviceL10n() {
  final locale = WidgetsBinding.instance.platformDispatcher.locale;
  final supported = AppLocalizations.supportedLocales
      .any((l) => l.languageCode == locale.languageCode);
  return lookupAppLocalizations(
    supported ? Locale(locale.languageCode) : const Locale('en'),
  );
}
