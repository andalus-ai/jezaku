import 'package:flutter_test/flutter_test.dart';
import 'package:jezaku_admin/theme/admin_theme.dart';
import 'package:jezaku_admin/widgets/admin_integration_notices.dart';
import 'package:jezaku_admin/widgets/admin_metric_card.dart';
import 'package:jezaku_admin/widgets/admin_section_heading.dart';
import 'package:jezaku_admin/widgets/admin_state_label.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(Widget child, {ThemeData? theme, double width = 400}) {
  return MaterialApp(
    theme: theme ?? AdminTheme.light(),
    home: Scaffold(
      body: Center(child: SizedBox(width: width, child: child)),
    ),
  );
}

void main() {
  group('AdminStateLabel', () {
    testWidgets('shows its icon and text', (tester) async {
      await tester.pumpWidget(
        _host(
          const AdminStateLabel(
            label: 'Unavailable',
            icon: Icons.cloud_off_outlined,
          ),
        ),
      );

      expect(find.text('Unavailable'), findsOneWidget);
      expect(find.byIcon(Icons.cloud_off_outlined), findsOneWidget);
    });

    testWidgets('takes only the width it needs', (tester) async {
      await tester.pumpWidget(
        _host(
          // Align loosens the host's tight width so the label's own size shows.
          const Align(
            alignment: Alignment.centerLeft,
            child: AdminStateLabel(label: 'Stale', icon: Icons.history),
          ),
        ),
      );

      expect(tester.getSize(find.byType(AdminStateLabel)).width, lessThan(120));
    });
  });

  group('AdminMetricCard', () {
    testWidgets('shows title, value and detail', (tester) async {
      await tester.pumpWidget(
        _host(
          const AdminMetricCard(
            title: 'Active operators',
            value: 'Unavailable',
            detail: 'Identity service not connected',
            icon: Icons.people_outline,
          ),
        ),
      );

      expect(find.text('Active operators'), findsOneWidget);
      expect(find.text('Unavailable'), findsOneWidget);
      expect(find.text('Identity service not connected'), findsOneWidget);
      expect(find.byIcon(Icons.people_outline), findsOneWidget);
    });

    testWidgets('always says it is not connected', (tester) async {
      await tester.pumpWidget(
        _host(
          const AdminMetricCard(
            title: 'Open reports',
            value: 'Unavailable',
            detail: 'Safety service not connected',
            icon: Icons.flag_outlined,
          ),
        ),
      );

      expect(find.text('Not connected'), findsOneWidget);
      expect(find.byType(AdminStateLabel), findsOneWidget);
    });

    testWidgets('renders in the dark theme', (tester) async {
      await tester.pumpWidget(
        _host(
          const AdminMetricCard(
            title: 'Jobs',
            value: 'Unavailable',
            detail: 'Operations not connected',
            icon: Icons.work_outline,
          ),
          theme: AdminTheme.dark(),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Jobs'), findsOneWidget);
    });
  });

  group('AdminSectionHeading', () {
    testWidgets('shows the title and subtitle', (tester) async {
      await tester.pumpWidget(
        _host(
          const AdminSectionHeading(
            title: 'Management areas',
            subtitle: 'Where operators work',
          ),
        ),
      );

      expect(find.text('Management areas'), findsOneWidget);
      expect(find.text('Where operators work'), findsOneWidget);
    });

    testWidgets('the title sits above the subtitle', (tester) async {
      await tester.pumpWidget(
        _host(
          const AdminSectionHeading(title: 'Title', subtitle: 'Subtitle'),
        ),
      );

      expect(
        tester.getTopLeft(find.text('Title')).dy,
        lessThan(tester.getTopLeft(find.text('Subtitle')).dy),
      );
    });
  });

  group('integration notices', () {
    testWidgets('connection notice says values are not simulated',
        (tester) async {
      await tester.pumpWidget(_host(const AdminConnectionNotice()));

      expect(
        find.text('Backend integrations are not connected'),
        findsOneWidget,
      );
      expect(
        find.textContaining('intentionally not simulated'),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.info_outline), findsOneWidget);
    });

    testWidgets('connection notice fills the available width',
        (tester) async {
      await tester.pumpWidget(_host(const AdminConnectionNotice(), width: 500));

      expect(tester.getSize(find.byType(AdminConnectionNotice)).width, 500);
    });

    testWidgets('footer note keeps actions gated on verification',
        (tester) async {
      await tester.pumpWidget(_host(const AdminFooterNote()));

      expect(
        find.textContaining('enabled only after authentication'),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.verified_user_outlined), findsOneWidget);
    });

    testWidgets('footer note wraps on a narrow screen without overflow',
        (tester) async {
      await tester.pumpWidget(_host(const AdminFooterNote(), width: 180));

      expect(tester.takeException(), isNull);
    });
  });
}
