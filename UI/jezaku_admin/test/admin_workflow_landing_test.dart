import 'package:flutter_test/flutter_test.dart';
import 'package:jezaku_admin/models/admin_section.dart';
import 'package:jezaku_admin/models/workflow_landing.dart';
import 'package:jezaku_admin/theme/admin_theme.dart';
import 'package:jezaku_admin/widgets/admin_section_placeholder.dart';
import 'package:jezaku_admin/widgets/admin_workflow_capability_card.dart';
import 'package:jezaku_admin/widgets/admin_workflow_landing.dart';
import 'package:material_ui/material_ui.dart';

AdminSection _section(String label) =>
    adminSections.singleWhere((section) => section.label == label);

Widget _host(Widget child, {ThemeData? theme}) {
  return MaterialApp(
    theme: theme ?? AdminTheme.light(),
    home: Scaffold(body: child),
  );
}

void _bigView(WidgetTester tester) {
  tester.view.physicalSize = const Size(1200, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  group('WorkflowLanding.forSection', () {
    test('People & Access and Trust & Safety have landings', () {
      expect(
        WorkflowLanding.forSection(_section('People & Access')),
        same(WorkflowLanding.peopleAccess),
      );
      expect(
        WorkflowLanding.forSection(_section('Trust & Safety')),
        same(WorkflowLanding.trustSafety),
      );
    });

    test('other areas have none', () {
      final others = adminSections.where(
        (s) =>
            s.label != WorkflowLanding.peopleAccessLabel &&
            s.label != WorkflowLanding.trustSafetyLabel,
      );
      for (final section in others) {
        expect(WorkflowLanding.forSection(section), isNull, reason: section.label);
      }
    });

    test('the labels the landings key on exist in the section list', () {
      final labels = adminSections.map((s) => s.label);
      expect(labels, contains(WorkflowLanding.peopleAccessLabel));
      expect(labels, contains(WorkflowLanding.trustSafetyLabel));
    });

    test('capabilities are complete', () {
      expect(WorkflowLanding.peopleAccess.capabilities, hasLength(4));
      expect(WorkflowLanding.trustSafety.capabilities, hasLength(3));
      for (final landing in [
        WorkflowLanding.peopleAccess,
        WorkflowLanding.trustSafety,
      ]) {
        expect(landing.subtitle, isNotEmpty);
        for (final c in landing.capabilities) {
          expect(c.title, isNotEmpty);
          expect(c.detail, isNotEmpty);
          expect(c.status, isNotEmpty, reason: c.title);
        }
      }
    });

    test('no capability claims to be live', () {
      for (final landing in [
        WorkflowLanding.peopleAccess,
        WorkflowLanding.trustSafety,
      ]) {
        for (final c in landing.capabilities) {
          expect(c.status.toLowerCase(), isNot(contains('live')),
              reason: c.title);
        }
      }
    });
  });

  group('AdminWorkflowCapabilityCard', () {
    testWidgets('shows title, detail and status', (tester) async {
      await tester.pumpWidget(
        _host(
          const AdminWorkflowCapabilityCard(
            capability: WorkflowCapability(
              icon: Icons.flag_outlined,
              title: 'Reports',
              detail: 'Not verified',
              status: 'Contract not verified',
            ),
          ),
        ),
      );

      expect(find.text('Reports'), findsOneWidget);
      expect(find.text('Not verified'), findsOneWidget);
      expect(find.text('Contract not verified'), findsOneWidget);
      expect(find.byIcon(Icons.flag_outlined), findsOneWidget);
    });
  });

  group('AdminWorkflowLanding', () {
    testWidgets('People & Access lists its four capabilities', (tester) async {
      _bigView(tester);
      await tester.pumpWidget(
        _host(
          AdminWorkflowLanding(
            section: _section('People & Access'),
            landing: WorkflowLanding.peopleAccess,
          ),
        ),
      );

      expect(find.text('People & Access'), findsOneWidget);
      expect(find.text(WorkflowLanding.peopleAccess.subtitle), findsOneWidget);
      expect(find.byType(AdminWorkflowCapabilityCard), findsNWidgets(4));
      expect(find.text('Operator directory'), findsOneWidget);
      expect(
        find.textContaining('Backend integration is not connected.'),
        findsOneWidget,
      );
    });

    testWidgets('Trust & Safety separates moderation from spatial policy',
        (tester) async {
      _bigView(tester);
      await tester.pumpWidget(
        _host(
          AdminWorkflowLanding(
            section: _section('Trust & Safety'),
            landing: WorkflowLanding.trustSafety,
          ),
        ),
      );

      expect(find.byType(AdminWorkflowCapabilityCard), findsNWidgets(3));
      expect(find.text('Reports and content moderation'), findsOneWidget);
      expect(find.text('Spatial restriction policy'), findsOneWidget);
      expect(find.text('Authority provisioning'), findsOneWidget);
    });

    testWidgets('offers no buttons that could act', (tester) async {
      _bigView(tester);
      await tester.pumpWidget(
        _host(
          AdminWorkflowLanding(
            section: _section('Trust & Safety'),
            landing: WorkflowLanding.trustSafety,
          ),
        ),
      );

      expect(find.byType(FilledButton), findsNothing);
      expect(find.byType(ElevatedButton), findsNothing);
      expect(find.byType(OutlinedButton), findsNothing);
    });

    testWidgets('renders in the dark theme', (tester) async {
      _bigView(tester);
      await tester.pumpWidget(
        _host(
          AdminWorkflowLanding(
            section: _section('People & Access'),
            landing: WorkflowLanding.peopleAccess,
          ),
          theme: AdminTheme.dark(),
        ),
      );

      expect(tester.takeException(), isNull);
    });
  });

  group('AdminSectionPlaceholder', () {
    testWidgets('an area with a landing shows the landing', (tester) async {
      _bigView(tester);
      await tester.pumpWidget(
        _host(AdminSectionPlaceholder(section: _section('People & Access'))),
      );

      expect(find.byType(AdminWorkflowLanding), findsOneWidget);
      expect(find.text('Not implemented'), findsNothing);
    });

    testWidgets('any other area says it is not implemented', (tester) async {
      _bigView(tester);
      final section = _section('Audit');
      await tester.pumpWidget(
        _host(AdminSectionPlaceholder(section: section)),
      );

      expect(find.byType(AdminWorkflowLanding), findsNothing);
      expect(find.text(section.label), findsOneWidget);
      expect(find.text(section.description), findsOneWidget);
      expect(find.text('Not implemented'), findsOneWidget);
      expect(
        find.textContaining('documented, authorized management contract'),
        findsOneWidget,
      );
    });
  });
}
