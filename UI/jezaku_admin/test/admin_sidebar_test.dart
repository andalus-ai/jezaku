import 'package:flutter_test/flutter_test.dart';
import 'package:jezaku_admin/models/admin_section.dart';
import 'package:jezaku_admin/theme/admin_theme.dart';
import 'package:jezaku_admin/widgets/admin_brand_mark.dart';
import 'package:jezaku_admin/widgets/admin_context_pill.dart';
import 'package:jezaku_admin/widgets/admin_sidebar.dart';
import 'package:material_ui/material_ui.dart';

Widget _sidebar({
  int selectedIndex = 0,
  bool expanded = true,
  ValueChanged<int>? onSelect,
  VoidCallback? onToggle,
  ThemeData? theme,
}) {
  return MaterialApp(
    theme: theme ?? AdminTheme.light(),
    home: Scaffold(
      body: Align(
        alignment: Alignment.centerLeft,
        child: SizedBox(
          width: expanded ? 264 : 80,
          height: 900,
          child: AdminSidebar(
            selectedIndex: selectedIndex,
            expanded: expanded,
            onSelect: onSelect ?? (_) {},
            onToggle: onToggle,
          ),
        ),
      ),
    ),
  );
}

void _tallView(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  group('AdminSidebar expanded', () {
    testWidgets('shows the brand, heading, every area and the status note',
        (tester) async {
      _tallView(tester);
      await tester.pumpWidget(_sidebar());

      expect(find.text('JEZAKU'), findsOneWidget);
      expect(find.text('ADMIN CONSOLE'), findsOneWidget);
      expect(find.text('MANAGEMENT'), findsOneWidget);
      expect(find.text('Backend integrations pending'), findsOneWidget);
      for (final section in adminSections) {
        expect(find.text(section.label), findsOneWidget, reason: section.label);
      }
    });

    testWidgets('tapping an area reports its index', (tester) async {
      _tallView(tester);
      final selected = <int>[];
      await tester.pumpWidget(_sidebar(onSelect: selected.add));

      await tester.tap(find.text('Audit'));
      await tester.pump();

      expect(selected, [
        adminSections.indexWhere((section) => section.label == 'Audit'),
      ]);
    });

    testWidgets('marks only the selected area with the accent bar',
        (tester) async {
      _tallView(tester);
      await tester.pumpWidget(_sidebar(selectedIndex: 2));

      final bars = tester
          .widgetList<Container>(find.byType(Container))
          .where((c) => c.constraints?.maxWidth == 3 && c.margin != null);
      expect(bars, hasLength(1));
    });

    testWidgets('announces which area is selected', (tester) async {
      _tallView(tester);
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_sidebar(selectedIndex: 2));

      expect(
        tester.getSemantics(find.text(adminSections[2].label)),
        containsSemantics(isSelected: true),
      );
      expect(
        tester.getSemantics(find.text(adminSections[1].label)),
        isNot(containsSemantics(isSelected: true)),
      );
      expect(
        tester.getSemantics(find.text(adminSections[3].label)),
        isNot(containsSemantics(isSelected: true)),
      );
      handle.dispose();
    });

    testWidgets('the collapse button calls onToggle', (tester) async {
      _tallView(tester);
      var toggled = 0;
      await tester.pumpWidget(_sidebar(onToggle: () => toggled++));

      await tester.tap(find.byTooltip('Collapse sidebar'));
      await tester.pump();

      expect(toggled, 1);
    });

    testWidgets('has no collapse button when the layout owns the width',
        (tester) async {
      _tallView(tester);
      await tester.pumpWidget(_sidebar());

      expect(find.byTooltip('Collapse sidebar'), findsNothing);
    });

    testWidgets('renders in the dark theme', (tester) async {
      _tallView(tester);
      await tester.pumpWidget(_sidebar(theme: AdminTheme.dark()));

      expect(tester.takeException(), isNull);
    });
  });

  group('AdminSidebar collapsed', () {
    testWidgets('shows icons with the labels as tooltips, not text',
        (tester) async {
      _tallView(tester);
      await tester.pumpWidget(_sidebar(expanded: false));

      expect(find.text('JEZAKU'), findsNothing);
      expect(find.text('MANAGEMENT'), findsNothing);
      expect(find.text('Audit'), findsNothing);
      expect(find.byTooltip('Audit'), findsOneWidget);
      for (final section in adminSections) {
        expect(find.byIcon(section.icon), findsOneWidget, reason: section.label);
      }
    });

    testWidgets('announces the selected area, named by its tooltip', (tester) async {
      _tallView(tester);
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_sidebar(expanded: false, selectedIndex: 1));

      expect(
        tester.getSemantics(find.byTooltip(adminSections[1].label)),
        containsSemantics(tooltip: adminSections[1].label, isSelected: true),
      );
      expect(
        tester.getSemantics(find.byTooltip(adminSections[2].label)),
        isNot(containsSemantics(isSelected: true)),
      );
      handle.dispose();
    });

    testWidgets('tapping an icon reports its index', (tester) async {
      _tallView(tester);
      final selected = <int>[];
      await tester.pumpWidget(
        _sidebar(expanded: false, onSelect: selected.add),
      );

      await tester.tap(find.byTooltip('Audit'));
      await tester.pump();

      expect(selected, [
        adminSections.indexWhere((section) => section.label == 'Audit'),
      ]);
    });

    testWidgets('the menu button expands the sidebar', (tester) async {
      _tallView(tester);
      var toggled = 0;
      await tester.pumpWidget(
        _sidebar(expanded: false, onToggle: () => toggled++),
      );

      await tester.tap(find.byTooltip('Expand sidebar'));
      await tester.pump();

      expect(toggled, 1);
    });

    testWidgets('the menu button is disabled without onToggle',
        (tester) async {
      _tallView(tester);
      await tester.pumpWidget(_sidebar(expanded: false));

      final button = tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, Icons.menu_open_rounded),
      );
      expect(button.onPressed, isNull);
    });
  });

  group('AdminBrandMark', () {
    testWidgets('is a square logo tile', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AdminTheme.light(),
          home: const Scaffold(body: Center(child: AdminBrandMark())),
        ),
      );

      expect(tester.getSize(find.byType(AdminBrandMark)), const Size(34, 34));
      expect(find.byIcon(Icons.layers_rounded), findsOneWidget);
    });
  });

  group('AdminContextPill', () {
    Widget pill(String label) => MaterialApp(
          theme: AdminTheme.light(),
          home: Scaffold(
            body: Center(
              child: AdminContextPill(icon: Icons.cloud_outlined, label: label),
            ),
          ),
        );

    testWidgets('shows its icon and label', (tester) async {
      await tester.pumpWidget(pill('Staging'));

      expect(find.text('Staging'), findsOneWidget);
      expect(find.byIcon(Icons.cloud_outlined), findsOneWidget);
    });

    testWidgets('never grows past 190 and ellipsizes a long label',
        (tester) async {
      await tester.pumpWidget(
        pill('A very long environment name that cannot possibly fit here'),
      );

      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byType(AdminContextPill)).width,
        lessThanOrEqualTo(190),
      );
    });
  });
}
