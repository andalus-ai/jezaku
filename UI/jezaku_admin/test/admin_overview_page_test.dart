import 'package:flutter_test/flutter_test.dart';
import 'package:jezaku_admin/models/admin_section.dart';
import 'package:jezaku_admin/theme/admin_theme.dart';
import 'package:jezaku_admin/widgets/admin_activity_panel.dart';
import 'package:jezaku_admin/widgets/admin_management_areas.dart';
import 'package:jezaku_admin/widgets/admin_metric_card.dart';
import 'package:jezaku_admin/widgets/admin_overview_page.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pump(
  WidgetTester tester, {
  required double width,
  ValueChanged<int>? onSelectSection,
  ThemeData? theme,
}) async {
  tester.view.physicalSize = Size(width, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? AdminTheme.light(),
      home: Scaffold(
        body: AdminOverviewPage(onSelectSection: onSelectSection ?? (_) {}),
      ),
    ),
  );
}

/// Number of distinct x positions of the metric cards, i.e. the columns.
int _metricColumnsOnScreen(WidgetTester tester) {
  final lefts = {
    for (final element in find.byType(AdminMetricCard).evaluate())
      tester.getTopLeft(find.byWidget(element.widget)).dx.round(),
  };
  return lefts.length;
}

void main() {
  group('layout rules', () {
    test('metric columns: 4 wide, 2 medium, 1 narrow', () {
      expect(AdminOverviewPage.metricColumns(1400), 4);
      expect(AdminOverviewPage.metricColumns(1100), 4);
      expect(AdminOverviewPage.metricColumns(1099), 2);
      expect(AdminOverviewPage.metricColumns(650), 2);
      expect(AdminOverviewPage.metricColumns(649), 1);
      expect(AdminOverviewPage.metricColumns(320), 1);
    });

    test('areas and activity sit side by side from 900', () {
      expect(AdminOverviewPage.isWideLayout(900), isTrue);
      expect(AdminOverviewPage.isWideLayout(899), isFalse);
    });
  });

  group('AdminOverviewPage', () {
    testWidgets('shows the title, notice, four unavailable signals and footer',
        (tester) async {
      await _pump(tester, width: 1400);

      expect(find.text('Platform overview'), findsOneWidget);
      expect(
        find.text('Backend integrations are not connected'),
        findsOneWidget,
      );
      expect(find.byType(AdminMetricCard), findsNWidgets(4));
      expect(find.text('Unavailable'), findsNWidgets(4));
      expect(find.text('Activity feed unavailable'), findsOneWidget);
      expect(find.textContaining('enabled only after authentication'),
          findsOneWidget);
    });

    testWidgets('the Refresh button is disabled until there is data',
        (tester) async {
      await _pump(tester, width: 1400);

      final refresh = tester.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, 'Refresh'),
      );
      expect(refresh.onPressed, isNull);
    });

    testWidgets('tapping a management area reports its index', (tester) async {
      final selected = <int>[];
      await _pump(tester, width: 1400, onSelectSection: selected.add);

      await tester.tap(find.text('Audit'));
      await tester.pump();

      expect(selected, [
        adminSections.indexWhere((section) => section.label == 'Audit'),
      ]);
    });

    testWidgets('wide: signals in four columns, areas beside activity',
        (tester) async {
      await _pump(tester, width: 1400);

      expect(_metricColumnsOnScreen(tester), 4);
      final areas = tester.getTopLeft(find.byType(AdminManagementAreas));
      final activity = tester.getTopLeft(find.byType(AdminActivityPanel));
      expect(activity.dx, greaterThan(areas.dx));
      expect(activity.dy, areas.dy);
    });

    testWidgets('medium: signals in two columns', (tester) async {
      await _pump(tester, width: 900);

      expect(_metricColumnsOnScreen(tester), 2);
    });

    testWidgets('narrow: one column and activity below the areas',
        (tester) async {
      await _pump(tester, width: 500);

      expect(_metricColumnsOnScreen(tester), 1);
      final areas = tester.getTopLeft(find.byType(AdminManagementAreas));
      final activity = tester.getTopLeft(find.byType(AdminActivityPanel));
      expect(activity.dy, greaterThan(areas.dy));
      expect(activity.dx, areas.dx);
      expect(tester.takeException(), isNull);
    });

    testWidgets('content stops growing at the maximum width', (tester) async {
      await _pump(tester, width: 2400);

      final heading = tester.getSize(find.byType(AdminManagementAreas)).width +
          tester.getSize(find.byType(AdminActivityPanel)).width;
      expect(heading, lessThanOrEqualTo(AdminOverviewPage.maxContentWidth));
    });

    testWidgets('renders in the dark theme', (tester) async {
      await _pump(tester, width: 1400, theme: AdminTheme.dark());

      expect(tester.takeException(), isNull);
    });
  });
}
