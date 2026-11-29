import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/app/theme/jejaku_theme.dart';
import 'package:jejaku/app/theme/readable_on.dart';
import 'package:jezaku_ds/jezaku_ds.dart'
    show JzRadius, JzTheme, JzThemeTokens;

void main() {
  group('JejakuTheme', () {
    test('provides a Material 3 light theme', () {
      final theme = JejakuTheme.light();

      expect(theme.useMaterial3, isTrue);
      expect(theme.colorScheme.brightness, Brightness.light);
      expect(theme.appBarTheme.centerTitle, isTrue);
      expect(
        theme.navigationBarTheme.backgroundColor,
        theme.colorScheme.surface,
      );
      expect(
        theme.navigationBarTheme.indicatorColor,
        theme.colorScheme.primaryContainer,
      );
      expect(
        theme.floatingActionButtonTheme.backgroundColor,
        theme.colorScheme.secondaryContainer,
      );
    });

    test('provides a Material 3 dark theme', () {
      final theme = JejakuTheme.dark();

      expect(theme.useMaterial3, isTrue);
      expect(theme.colorScheme.brightness, Brightness.dark);
      expect(theme.appBarTheme.centerTitle, isTrue);
      expect(
        theme.navigationBarTheme.backgroundColor,
        theme.colorScheme.surface,
      );
      expect(
        theme.navigationBarTheme.indicatorColor,
        theme.colorScheme.primaryContainer,
      );
      expect(
        theme.floatingActionButtonTheme.backgroundColor,
        theme.colorScheme.secondaryContainer,
      );
    });

    test('keeps the brand hue consistent across brightness modes', () {
      // Material 3 tones the same seed differently per brightness (light uses
      // a darker primary, dark a lighter one), so the primaries are never
      // equal. Their hue is what identifies the brand.
      final light = HSLColor.fromColor(JejakuTheme.light().colorScheme.primary);
      final dark = HSLColor.fromColor(JejakuTheme.dark().colorScheme.primary);

      expect((light.hue - dark.hue).abs(), lessThan(5));
    });

    test('is the design-system theme plus app chrome, in both brightnesses', () {
      // JzTheme now returns material_ui types, the same ones the app uses, so
      // whole values compare directly.
      final pairs = {
        JejakuTheme.light(): JzTheme.light(),
        JejakuTheme.dark(): JzTheme.dark(),
      };
      for (final entry in pairs.entries) {
        final app = entry.key;
        final ds = entry.value;
        expect(app.colorScheme, ds.colorScheme);
        expect(app.cardTheme.shape, ds.cardTheme.shape);
        expect(
          app.inputDecorationTheme.fillColor,
          ds.inputDecorationTheme.fillColor,
        );
        expect(app.extension<JzThemeTokens>(), isNotNull);
        expect(app.extension<JzThemeTokens>()!.success,
            ds.extension<JzThemeTokens>()!.success);
      }
    });

    test('uses design-system radii and borders for cards and inputs', () {
      final theme = JejakuTheme.light();
      final tokens = theme.extension<JzThemeTokens>()!;

      final card = theme.cardTheme.shape! as RoundedRectangleBorder;
      expect(card.borderRadius, BorderRadius.circular(JzRadius.lg));
      expect(card.side.color, tokens.border);

      final input =
          theme.inputDecorationTheme.enabledBorder! as OutlineInputBorder;
      expect(input.borderRadius, BorderRadius.circular(JzRadius.md));
      expect(theme.inputDecorationTheme.fillColor, tokens.surfaceSubtle);
    });
  });

  group('JzThemeTokens in the app', () {
    testWidgets('of() resolves the tokens installed by the app theme', (
      tester,
    ) async {
      late JzThemeTokens resolved;
      await tester.pumpWidget(
        MaterialApp(
          theme: JejakuTheme.dark(),
          home: Builder(
            builder: (context) {
              resolved = JzThemeTokens.of(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(resolved.danger, JzTheme.dark().extension<JzThemeTokens>()!.danger);
    });

    testWidgets('of() falls back to the ambient brightness without extension', (
      tester,
    ) async {
      late JzThemeTokens resolved;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: Brightness.dark),
          home: Builder(
            builder: (context) {
              resolved = JzThemeTokens.of(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(resolved.danger, JzTheme.dark().extension<JzThemeTokens>()!.danger);
    });
  });

  group('readableOn', () {
    test('picks white on dark fills and near-black on light fills', () {
      const white = Color(0xFFFFFFFF);
      const ink = Color(0xFF171827);

      expect(readableOn(const Color(0xFF000000)), white);
      expect(readableOn(const Color(0xFFFFFFFF)), ink);
    });

    test('is readable on the success colour in both themes', () {
      const white = Color(0xFFFFFFFF);
      const ink = Color(0xFF171827);
      // Light-theme status colours are dark enough for white text; the
      // dark-theme ones are light and need dark text.
      expect(
        readableOn(JzTheme.light().extension<JzThemeTokens>()!.success),
        white,
      );
      expect(
        readableOn(JzTheme.dark().extension<JzThemeTokens>()!.success),
        ink,
      );
    });
  });
}
