import 'package:flutter_test/flutter_test.dart';
import 'package:jezaku_admin/models/admin_section.dart';
import 'package:jezaku_admin/theme/admin_theme.dart';
import 'package:jezaku_admin/widgets/admin_activity_panel.dart';
import 'package:jezaku_admin/widgets/admin_management_areas.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(Widget child, {ThemeData? theme}) {
  return MaterialApp(
    theme: theme ?? AdminTheme.light(),
    home: Scaffold(
      body: SingleChildScrollView(
        child: Center(child: SizedBox(width: 600, child: child)),
      ),
    ),
  );
}

void _tallView(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  group('AdminManagementAreas', () {
    testWidgets('lists every area except Overview, each marked Planned',
        (tester) async {
      _tallView(tester);
      await tester.pumpWidget(_host(AdminManagementAreas(onSelect: (_) {})));

      expect(find.text('Management areas'), findsOneWidget);
      expect(find.text('Overview'), findsNothing);
      for (final section in adminSections.skip(1)) {
        expect(find.text(section.label), findsOneWidget, reason: section.label);
        expect(find.text(section.description), findsOneWidget);
      }
      expect(find.text('Planned'), findsNWidgets(adminSections.length - 1));
    });

    testWidgets('tapping an area reports its index in the section list',
        (tester) async {
      _tallView(tester);
      final selected = <int>[];
      await tester.pumpWidget(_host(AdminManagementAreas(onSelect: selected.add)));

      await tester.tap(find.text('Audit'));
      await tester.pump();

      expect(selected, [
        adminSections.indexWhere((section) => section.label == 'Audit'),
      ]);
    });

    testWidgets('works with a custom list of sections', (tester) async {
      _tallView(tester);
      final selected = <int>[];
      const sections = [
        AdminSection('Home', Icons.home_outlined, 'Start here'),
        AdminSection('Billing', Icons.receipt_outlined, 'Invoices'),
        AdminSection('Support', Icons.support_outlined, 'Tickets'),
      ];
      await tester.pumpWidget(
        _host(
          AdminManagementAreas(onSelect: selected.add, sections: sections),
        ),
      );

      expect(find.text('Home'), findsNothing);
      expect(find.text('Planned'), findsNWidgets(2));
      await tester.tap(find.text('Support'));
      await tester.pump();
      expect(selected, [2]);
    });

    testWidgets('renders in the dark theme', (tester) async {
      _tallView(tester);
      await tester.pumpWidget(
        _host(
          AdminManagementAreas(onSelect: (_) {}),
          theme: AdminTheme.dark(),
        ),
      );

      expect(tester.takeException(), isNull);
    });
  });

  group('AdminActivityPanel', () {
    testWidgets('says the activity feed is unavailable, never fake events',
        (tester) async {
      await tester.pumpWidget(_host(const AdminActivityPanel()));

      expect(find.text('Recent activity'), findsOneWidget);
      expect(find.text('Activity feed unavailable'), findsOneWidget);
      expect(
        find.text('Connect the audit service to view recent events.'),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.history_toggle_off), findsOneWidget);
    });

    testWidgets('renders in the dark theme', (tester) async {
      await tester.pumpWidget(
        _host(const AdminActivityPanel(), theme: AdminTheme.dark()),
      );

      expect(tester.takeException(), isNull);
    });
  });
}
