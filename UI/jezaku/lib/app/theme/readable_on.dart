import 'package:material_ui/material_ui.dart';

/// A readable foreground (white or near-black) for text and icons drawn on
/// [background].
///
/// Status colours from `JzThemeTokens` are dark in the light theme and light in
/// the dark theme, so a fixed white label on them would fail contrast in one of
/// the two; pick the foreground from the actual background instead.
Color readableOn(Color background) {
  return ThemeData.estimateBrightnessForColor(background) == Brightness.dark
      ? const Color(0xFFFFFFFF)
      : const Color(0xFF171827);
}
