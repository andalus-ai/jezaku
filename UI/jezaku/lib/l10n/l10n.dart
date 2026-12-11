import 'package:flutter/widgets.dart'
    show BuildContext, Locale, LocalizationsDelegate;
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;

import 'app_localizations.dart';
import 'app_localizations_en.dart';

export 'app_localizations.dart' show AppLocalizations;

/// Languages the app ships strings for. English is the template and the
/// fallback for any other device language.
const List<Locale> appSupportedLocales = [Locale('en'), Locale('id')];

/// Delegates for `MaterialApp.localizationsDelegates`: the app's own strings
/// plus the Material, widgets and Cupertino strings from `material_ui`.
final List<LocalizationsDelegate<dynamic>> appLocalizationsDelegates = [
  AppLocalizations.delegate,
  ...GlobalMaterialLocalizations.delegates,
];

extension AppLocalizationsContext on BuildContext {
  /// The app's strings for the current locale. Falls back to English when no
  /// delegate is installed (a bare `MaterialApp` in a widget test, the
  /// startup-failure screen), so a screen never throws for a missing setup.
  AppLocalizations get l10n =>
      AppLocalizations.of(this) ?? AppLocalizationsEn();
}
