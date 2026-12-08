import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_pose_source_presentation.dart';
import 'package:jejaku/features/ar_viewer/services/ar_pose_status.dart';
import 'package:jejaku/features/ar_viewer/widgets/ar_status_chips.dart';
import 'package:jezaku_ar/jezaku_ar.dart';
import 'package:material_ui/material_ui.dart';

final _now = DateTime.utc(2026, 12, 8, 9);

final _freshPose = ARPoseStatus(isTracking: true, lastFrameAt: _now, now: _now);
final _noPose = ARPoseStatus(isTracking: null, lastFrameAt: null, now: _now);

Widget _chips(ARPoseStatus pose, {double width = 800}) {
  return MaterialApp(
    home: Scaffold(
      body: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: width,
          child: ARStatusChips(
            assessment: ValueNotifier(const JejakuGeospatialAssessment.initial()),
            poseStatus: () => pose,
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('shows the placement chip and the pose chip', (tester) async {
    await tester.pumpWidget(_chips(_freshPose));

    expect(find.byKey(ARStatusChips.placementChipKey), findsOneWidget);
    expect(find.byKey(ARStatusChips.poseChipKey), findsOneWidget);
    expect(find.text('Approx.'), findsOneWidget);
    expect(find.text(_freshPose.shortLabel), findsOneWidget);
    expect(find.byIcon(_freshPose.icon), findsOneWidget);
  });

  testWidgets('pose chip follows the pose status it is given', (tester) async {
    await tester.pumpWidget(_chips(_noPose));

    expect(find.text('GPS fallback'), findsOneWidget);
    expect(find.text('AR tracking'), findsNothing);
    expect(find.byIcon(_noPose.icon), findsOneWidget);
  });

  testWidgets('pose chip tooltip carries the full explanation', (tester) async {
    await tester.pumpWidget(_chips(_noPose));

    final tooltip = tester.widget<Tooltip>(
      find.descendant(
        of: find.byKey(ARStatusChips.poseChipKey),
        matching: find.byType(Tooltip),
      ),
    );
    expect(tooltip.message, _noPose.sourceDetail);
  });

  testWidgets('chips wrap instead of overflowing on a narrow screen', (
    tester,
  ) async {
    await tester.pumpWidget(_chips(_freshPose, width: 200));

    expect(tester.takeException(), isNull);
    expect(find.byKey(ARStatusChips.placementChipKey), findsOneWidget);
    expect(find.byKey(ARStatusChips.poseChipKey), findsOneWidget);
  });
}
