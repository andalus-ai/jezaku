import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/models/ar_memory_scene_diagnostics.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_hud_counts.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_pose_source_presentation.dart';
import 'package:jejaku/features/ar_viewer/services/ar_pose_status.dart';
import 'package:jejaku/features/ar_viewer/widgets/ar_hud_pill_row.dart';
import 'package:jezaku_ar/jezaku_ar.dart';
import 'package:material_ui/material_ui.dart';

final _now = DateTime.utc(2026, 12, 8, 9);

final _freshPose = ARPoseStatus(isTracking: true, lastFrameAt: _now, now: _now);

const _counts = ARHudCounts(
  isWallTrail: false,
  total: 5,
  visible: 3,
  reliable: 2,
  review: 0,
);

Widget _row({
  ARPoseStatus? poseStatus,
  double headingDegrees = 123.6,
  ARHudCounts counts = _counts,
  ARMemorySceneDiagnostics diagnostics = const ARMemorySceneDiagnostics(),
  AsyncValue<JejakuARSessionPlan> plan = const AsyncLoading(),
  VoidCallback? onOpenDiagnostics,
}) {
  return MaterialApp(
    home: Scaffold(
      backgroundColor: Colors.black,
      body: Center(
        child: SizedBox(
          width: 800,
          child: ARHudPillRow(
            poseStatus: poseStatus ?? _freshPose,
            headingDegrees: headingDegrees,
            counts: counts,
            sceneDiagnostics: diagnostics,
            arSessionPlan: plan,
            onOpenDiagnostics: onOpenDiagnostics ?? () {},
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('shows heading with pose source, counts and scene status', (
    tester,
  ) async {
    const diagnostics = ARMemorySceneDiagnostics();
    await tester.pumpWidget(_row(diagnostics: diagnostics));

    expect(
      find.text('124 deg · ${_freshPose.shortLabel}'),
      findsOneWidget,
    );
    expect(find.text('3/5 in view'), findsOneWidget);
    expect(find.text('2 reliable'), findsOneWidget);
    expect(find.text(diagnostics.hudStatusLabel), findsOneWidget);
    expect(
      find.byKey(const ValueKey('ar_pose_source_hud')),
      findsOneWidget,
    );
  });

  testWidgets('shows the capability pills for the session check', (
    tester,
  ) async {
    await tester.pumpWidget(_row());

    expect(find.text('AR check'), findsOneWidget);
    expect(find.text('Rec check'), findsOneWidget);
  });

  testWidgets('a wall trail counts its own stops', (tester) async {
    await tester.pumpWidget(
      _row(
        counts: const ARHudCounts(
          isWallTrail: true,
          total: 4,
          visible: 1,
          reliable: 1,
          review: 0,
        ),
      ),
    );

    expect(find.text('1/4 trail in view'), findsOneWidget);
  });

  testWidgets('the review pill appears only when frames need review', (
    tester,
  ) async {
    await tester.pumpWidget(_row());
    expect(find.byIcon(Icons.warning_amber), findsNothing);

    await tester.pumpWidget(
      _row(
        counts: const ARHudCounts(
          isWallTrail: false,
          total: 5,
          visible: 3,
          reliable: 2,
          review: 2,
        ),
      ),
    );
    expect(find.text('2 review'), findsOneWidget);
  });

  testWidgets('the session health pill is hidden without session health', (
    tester,
  ) async {
    await tester.pumpWidget(_row());

    expect(
      find.byKey(const ValueKey('ar_session_health_hud')),
      findsNothing,
    );
  });

  testWidgets('tapping the scene status opens the diagnostics', (
    tester,
  ) async {
    var opened = 0;
    await tester.pumpWidget(_row(onOpenDiagnostics: () => opened++));

    await tester.tap(find.byKey(const ValueKey('ar_scene_diagnostics_hud')));

    expect(opened, 1);
  });
}
