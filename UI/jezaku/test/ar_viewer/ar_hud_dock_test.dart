import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/widgets/ar_hud_dock.dart';
import 'package:material_ui/material_ui.dart';

const _contentKey = ValueKey('dock_content');

Future<void> _pumpDock(WidgetTester tester, {required double contentHeight}) {
  return tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Stack(
          children: [
            ARBottomPanelDock(
              child: SizedBox(key: _contentKey, height: contentHeight),
            ),
          ],
        ),
      ),
    ),
  );
}

void main() {
  const screen = Size(800, 600);

  testWidgets('short content hugs the bottom inside the edge insets', (
    tester,
  ) async {
    tester.view.physicalSize = screen;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await _pumpDock(tester, contentHeight: 50);

    final rect = tester.getRect(find.byKey(_contentKey));
    expect(rect.left, ARHudLayout.edgeInset);
    expect(rect.right, screen.width - ARHudLayout.edgeInset);
    expect(rect.bottom, screen.height - ARHudLayout.dockBottomInset);
    expect(rect.height, 50);
  });

  testWidgets('tall content is capped to the dock height fraction', (
    tester,
  ) async {
    tester.view.physicalSize = screen;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await _pumpDock(tester, contentHeight: 2000);

    final dock = tester.getRect(find.byType(SingleChildScrollView));
    expect(
      dock.height,
      closeTo(screen.height * ARHudLayout.dockMaxHeightFraction, 0.001),
    );
    expect(dock.bottom, screen.height - ARHudLayout.dockBottomInset);
  });

  testWidgets('overflowing content scrolls from the bottom and clamps', (
    tester,
  ) async {
    tester.view.physicalSize = screen;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await _pumpDock(tester, contentHeight: 2000);

    final scroll = tester.widget<SingleChildScrollView>(
      find.byType(SingleChildScrollView),
    );
    expect(scroll.reverse, isTrue);
    expect(scroll.physics, isA<ClampingScrollPhysics>());
  });

  test('layout constants stay consistent with the top banners', () {
    expect(ARHudLayout.edgeInset, 16);
    expect(ARHudLayout.bannerTop, 112);
    expect(ARHudLayout.dockMaxHeightFraction, lessThan(0.5));
  });
}
