import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:jezaku_admin/theme/admin_theme.dart';

void main() {
  group('AdminTheme', () {
    test('builds Material 3 themes in matching brightnesses', () {
      final light = AdminTheme.light();
      final dark = AdminTheme.dark();

      expect(light.useMaterial3, isTrue);
      expect(dark.useMaterial3, isTrue);
      expect(light.colorScheme.brightness, Brightness.light);
      expect(dark.colorScheme.brightness, Brightness.dark);
    });

    test('light theme seeds its scheme from the brand colour', () {
      expect(
        AdminTheme.light().colorScheme,
        ColorScheme.fromSeed(
          seedColor: AdminTheme.brand,
          brightness: Brightness.light,
        ),
      );
    });

    test('light inputs keep a 2px primary focus ring and padding', () {
      final theme = AdminTheme.light();
      final focused =
          theme.inputDecorationTheme.focusedBorder! as OutlineInputBorder;

      expect(focused.borderSide.width, 2);
      expect(focused.borderSide.color, theme.colorScheme.primary);
      expect(
        theme.inputDecorationTheme.contentPadding,
        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      );
    });

    test('cards are flat, bordered and card-radius in both themes', () {
      for (final theme in [AdminTheme.light(), AdminTheme.dark()]) {
        final shape = theme.cardTheme.shape! as RoundedRectangleBorder;

        expect(theme.cardTheme.elevation, 0);
        expect(shape.borderRadius, BorderRadius.circular(14));
        expect(shape.side.style, BorderStyle.solid);
      }
    });
  });
}
