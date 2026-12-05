import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/widgets/ar_top_controls.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(Widget child) {
  return MaterialApp(home: Scaffold(body: Align(child: child)));
}

void main() {
  group('ARTopLeftControls', () {
    testWidgets('visible HUD: back, hide and settings all work', (
      tester,
    ) async {
      var back = 0;
      var toggle = 0;
      var settings = 0;
      await tester.pumpWidget(
        _host(
          ARTopLeftControls(
            isHudVisible: true,
            onBack: () => back++,
            onToggleHud: () => toggle++,
            onOpenSettings: () => settings++,
          ),
        ),
      );

      expect(find.text('Hide UI'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.tap(find.text('Hide UI'));
      await tester.tap(find.byKey(const ValueKey('ar_hud_settings_button')));
      expect([back, toggle, settings], [1, 1, 1]);
    });

    testWidgets('hidden HUD keeps only back and Show UI', (tester) async {
      var toggle = 0;
      await tester.pumpWidget(
        _host(
          ARTopLeftControls(
            isHudVisible: false,
            onBack: () {},
            onToggleHud: () => toggle++,
            onOpenSettings: () {},
          ),
        ),
      );

      expect(find.text('Show UI'), findsOneWidget);
      expect(find.byTooltip('Back'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('ar_hud_settings_button')),
        findsNothing,
      );
      await tester.tap(find.byKey(const ValueKey('ar_hud_visibility_button')));
      expect(toggle, 1);
    });
  });

  group('ARTopRightControls', () {
    testWidgets('recenter and card toggle report taps', (tester) async {
      var recenter = 0;
      var toggle = 0;
      await tester.pumpWidget(
        _host(
          ARTopRightControls(
            areCardsShown: true,
            onRecenter: () => recenter++,
            onToggleCards: () => toggle++,
          ),
        ),
      );

      expect(find.byTooltip('Hide photo cards'), findsOneWidget);
      await tester.tap(find.byTooltip('Recenter anchors'));
      await tester.tap(find.byTooltip('Hide photo cards'));
      expect([recenter, toggle], [1, 1]);
    });

    testWidgets('names the toggle by what it will do', (tester) async {
      await tester.pumpWidget(
        _host(
          ARTopRightControls(
            areCardsShown: false,
            onRecenter: () {},
            onToggleCards: () {},
          ),
        ),
      );

      expect(find.byTooltip('Show photo cards'), findsOneWidget);
      expect(find.byIcon(Icons.hide_image_outlined), findsOneWidget);
    });
  });
}
