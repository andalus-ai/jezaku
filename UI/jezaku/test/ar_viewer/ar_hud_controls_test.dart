import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/widgets/ar_hud_controls.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(Widget child) {
  return MaterialApp(home: Scaffold(body: Center(child: child)));
}

void main() {
  group('GlassIconButton', () {
    testWidgets('shows a tooltip and reports taps', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _host(
          GlassIconButton(
            tooltip: 'Close viewer',
            icon: Icons.close,
            onPressed: () => taps++,
          ),
        ),
      );

      expect(find.byTooltip('Close viewer'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close));
      expect(taps, 1);
    });
  });

  group('GlassPillButton', () {
    testWidgets('is labelled with text and reports taps', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _host(
          GlassPillButton(
            label: 'Hide HUD',
            icon: Icons.visibility_off,
            onPressed: () => taps++,
          ),
        ),
      );

      expect(find.text('Hide HUD'), findsOneWidget);
      await tester.tap(find.text('Hide HUD'));
      expect(taps, 1);
    });

    testWidgets('keeps a 48 dp touch target', (tester) async {
      await tester.pumpWidget(
        _host(
          GlassPillButton(
            label: 'Hide',
            icon: Icons.visibility_off,
            onPressed: () {},
          ),
        ),
      );

      final size = tester.getSize(find.byType(GlassPillButton));
      expect(size.height, greaterThanOrEqualTo(48));
      expect(size.width, greaterThanOrEqualTo(48));
    });
  });

  group('HudPill', () {
    testWidgets('shows its label', (tester) async {
      await tester.pumpWidget(
        _host(
          const HudPill(
            icon: Icons.straighten,
            label: '12 m',
            color: Colors.cyan,
          ),
        ),
      );

      expect(find.text('12 m'), findsOneWidget);
      expect(find.byIcon(Icons.straighten), findsOneWidget);
    });

    testWidgets('adds a tooltip only when one is given', (tester) async {
      await tester.pumpWidget(
        _host(
          const HudPill(
            icon: Icons.straighten,
            label: '12 m',
            color: Colors.cyan,
          ),
        ),
      );
      expect(find.byType(Tooltip), findsNothing);

      await tester.pumpWidget(
        _host(
          const HudPill(
            icon: Icons.straighten,
            label: '12 m',
            color: Colors.cyan,
            tooltip: 'Distance',
          ),
        ),
      );
      expect(find.byTooltip('Distance'), findsOneWidget);

      await tester.pumpWidget(
        _host(
          const HudPill(
            icon: Icons.straighten,
            label: '12 m',
            color: Colors.cyan,
            tooltip: '',
          ),
        ),
      );
      expect(find.byType(Tooltip), findsNothing);
    });

    testWidgets('reports taps only when onTap is set', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _host(
          HudPill(
            icon: Icons.layers,
            label: 'Layers',
            color: Colors.cyan,
            onTap: () => taps++,
          ),
        ),
      );
      await tester.tap(find.text('Layers'));
      expect(taps, 1);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is MouseRegion &&
              widget.cursor == SystemMouseCursors.click,
        ),
        findsOneWidget,
      );

      await tester.pumpWidget(
        _host(
          const HudPill(
            icon: Icons.layers,
            label: 'Layers',
            color: Colors.cyan,
          ),
        ),
      );
      await tester.tap(find.text('Layers'));
      expect(taps, 1);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is MouseRegion &&
              widget.cursor == SystemMouseCursors.click,
        ),
        findsNothing,
      );
    });
  });
}
