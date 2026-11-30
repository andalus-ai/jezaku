import 'package:material_ui/material_ui.dart';

/// Light and dark themes for the admin console.
///
/// The console keeps its own cool slate palette (it is an operator tool, not
/// the consumer app), but is built on `material_ui` like the shared
/// `jezaku_ds` components so both install on the same `MaterialApp`.
abstract final class AdminTheme {
  static const Color brand = Color(0xFF245B73);
  static const Color _darkSeed = Color(0xFF78BBD0);

  static const double _cardRadius = 14;
  static const double _inputRadius = 10;

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: brand,
      brightness: Brightness.light,
    );
    const border = BorderSide(color: Color(0xFFE1E7EB));

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: const Color(0xFFF5F7F9),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFFF5F7F9),
        foregroundColor: Color(0xFF18252D),
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(_cardRadius),
          side: const BorderSide(color: Color(0xFFE5EAEE)),
        ),
      ),
      dividerColor: const Color(0xFFE8EDF0),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        // Dense, form-friendly padding and a 2px primary focus ring: both used
        // to come from AlhambraTheme and are kept so keyboard focus stays
        // clearly visible.
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 8,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_inputRadius),
          borderSide: border,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_inputRadius),
          borderSide: border,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_inputRadius),
          borderSide: BorderSide(color: scheme.primary, width: 2),
        ),
      ),
    );
  }

  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(
      seedColor: _darkSeed,
      brightness: Brightness.dark,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: const Color(0xFF10171C),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF10171C),
        foregroundColor: Color(0xFFE8F0F3),
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: const Color(0xFF182229),
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(_cardRadius),
          side: const BorderSide(color: Color(0xFF2A3942)),
        ),
      ),
      dividerColor: const Color(0xFF2A3942),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF182229),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_inputRadius),
        ),
      ),
    );
  }
}
