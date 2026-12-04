import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/models/ar_memory_scene_diagnostics.dart';
import 'package:jejaku/features/ar_viewer/widgets/ar_diagnostics_tiles.dart';
import 'package:material_ui/material_ui.dart';

const _issue = ARMemoryCloudAnchorIssue(
  memoryId: 'memory_42',
  title: 'Old town frame',
  reasonLabel: 'Cloud anchor expired',
  actionLabel: 'Refresh scene to renew this cloud anchor',
);

Widget _host(Widget child) {
  return MaterialApp(home: Scaffold(body: child));
}

void main() {
  group('DiagnosticsRow', () {
    testWidgets('shows the icon, label and value', (tester) async {
      await tester.pumpWidget(
        _host(
          const DiagnosticsRow(
            icon: Icons.gps_fixed,
            label: 'GPS',
            value: '±3 m',
          ),
        ),
      );

      expect(find.byIcon(Icons.gps_fixed), findsOneWidget);
      expect(find.text('GPS'), findsOneWidget);
      expect(find.text('±3 m'), findsOneWidget);
    });

    testWidgets('colours the value when asked, white otherwise', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const DiagnosticsRow(
            icon: Icons.gps_fixed,
            label: 'GPS',
            value: 'weak',
            valueColor: Colors.redAccent,
          ),
        ),
      );
      expect(
        tester.widget<Text>(find.text('weak')).style?.color,
        Colors.redAccent,
      );

      await tester.pumpWidget(
        _host(
          const DiagnosticsRow(
            icon: Icons.gps_fixed,
            label: 'GPS',
            value: 'fine',
          ),
        ),
      );
      expect(
        tester.widget<Text>(find.text('fine')).style?.color,
        Colors.white,
      );
    });
  });

  group('DiagnosticsIssueTile', () {
    testWidgets('shows the issue, its reason and what to do', (tester) async {
      await tester.pumpWidget(_host(const DiagnosticsIssueTile(issue: _issue)));

      expect(
        find.byKey(const ValueKey('ar_scene_diagnostics_issue_memory_42')),
        findsOneWidget,
      );
      expect(find.text('Old town frame'), findsOneWidget);
      expect(find.text('Cloud anchor expired'), findsOneWidget);
      expect(
        find.text('Refresh scene to renew this cloud anchor'),
        findsOneWidget,
      );
      expect(find.text('memory_42'), findsOneWidget);
    });

    testWidgets('shows no focus affordance without onTap', (
      tester,
    ) async {
      await tester.pumpWidget(_host(const DiagnosticsIssueTile(issue: _issue)));

      expect(find.byIcon(Icons.center_focus_strong), findsNothing);
    });

    testWidgets('focuses the frame on tap when onTap is set', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _host(DiagnosticsIssueTile(issue: _issue, onTap: () => taps++)),
      );

      expect(find.byIcon(Icons.center_focus_strong), findsOneWidget);
      await tester.tap(find.text('Old town frame'));
      expect(taps, 1);
    });
  });
}
