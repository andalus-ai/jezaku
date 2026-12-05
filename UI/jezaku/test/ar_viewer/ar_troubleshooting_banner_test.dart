import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_troubleshooting_summary.dart';
import 'package:jejaku/features/ar_viewer/widgets/ar_troubleshooting_banner.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(ARTroubleshootingSummary summary, VoidCallback onTap) {
  return MaterialApp(
    home: Scaffold(
      body: ARTroubleshootingBanner(summary: summary, onTap: onTap),
    ),
  );
}

void main() {
  group('ARTroubleshootingBanner', () {
    testWidgets('shows the fault, its message and the troubleshoot cue', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const ARTroubleshootingSummary(
            title: 'Scene synchronization issue',
            message: 'Scene sync failed',
            isDeviceLimitation: false,
          ),
          () {},
        ),
      );

      expect(find.text('Scene synchronization issue'), findsOneWidget);
      expect(find.text('Scene sync failed'), findsOneWidget);
      expect(find.text('TROUBLESHOOT · View details'), findsOneWidget);
      expect(find.byIcon(Icons.build_circle_outlined), findsOneWidget);
      expect(find.byIcon(Icons.info_outline), findsNothing);
    });

    testWidgets('marks a device limitation with an info icon', (tester) async {
      await tester.pumpWidget(
        _host(
          const ARTroubleshootingSummary(
            title: 'Device capability limitation',
            message: 'This device cannot provide: depth.',
            isDeviceLimitation: true,
          ),
          () {},
        ),
      );

      expect(find.text('DEVICE LIMITATION · View details'), findsOneWidget);
      expect(find.byIcon(Icons.info_outline), findsOneWidget);
      expect(find.byIcon(Icons.build_circle_outlined), findsNothing);
    });

    testWidgets('opens the details when tapped', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _host(
          const ARTroubleshootingSummary(
            title: 'Cloud anchor needs attention',
            message: '1 cloud anchor needs attention',
            isDeviceLimitation: false,
          ),
          () => taps++,
        ),
      );

      await tester.tap(find.byKey(const ValueKey('ar_troubleshooting_summary')));
      expect(taps, 1);
    });

    testWidgets('clips a long message to three lines', (tester) async {
      await tester.pumpWidget(
        _host(
          ARTroubleshootingSummary(
            title: 'Long',
            message: List.filled(60, 'word').join(' '),
            isDeviceLimitation: false,
          ),
          () {},
        ),
      );

      final text = tester.widget<Text>(find.textContaining('word word'));
      expect(text.maxLines, 3);
      expect(text.overflow, TextOverflow.ellipsis);
    });
  });
}
