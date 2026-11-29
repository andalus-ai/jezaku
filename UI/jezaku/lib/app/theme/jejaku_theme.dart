import 'package:jezaku_ds/jezaku_ds.dart' show JzElevation, JzRadius, JzTheme;
import 'package:material_ui/material_ui.dart';

/// Centralized application themes.
///
/// Built on the Jezaku design system's [JzTheme] (seed colour, Material 3
/// colour scheme, card and input styling, and the `JzThemeTokens` semantic
/// colours), so the app and the admin console share one visual language. Only
/// app-specific chrome is layered on top here. Feature screens consume
/// semantic [ThemeData] roles and `JzThemeTokens.of(context)` instead of
/// defining app-wide styling.
abstract final class JejakuTheme {
  static ThemeData light() => _withAppChrome(JzTheme.light());

  static ThemeData dark() => _withAppChrome(JzTheme.dark());

  static ThemeData _withAppChrome(ThemeData base) {
    final colorScheme = base.colorScheme;
    return base.copyWith(
      appBarTheme: const AppBarTheme(
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.transparent,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colorScheme.surface,
        indicatorColor: colorScheme.primaryContainer,
        elevation: JzElevation.flat,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: colorScheme.secondaryContainer,
        foregroundColor: colorScheme.onSecondaryContainer,
        elevation: JzElevation.medium,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(JzRadius.lg),
        ),
      ),
    );
  }
}
