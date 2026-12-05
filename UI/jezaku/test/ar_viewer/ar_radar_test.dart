import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/models/ar_memory_projection.dart';
import 'package:jejaku/features/ar_viewer/widgets/ar_radar.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jezaku_ar/jezaku_ar.dart';
import 'package:material_ui/material_ui.dart';

ARMemoryProjection _anchor({
  String id = 'a',
  bool isPrivate = false,
  double gpsAccuracyMeters = 3,
  bool visible = true,
  double distanceMeters = 12,
  double bearingDegrees = 0,
}) {
  final memory = AnchorMemory(
    id: id,
    title: 'Frame a',
    caption: '',
    distanceLabel: '12 m',
    capturedAgo: 'today',
    locationLabel: 'Bandung',
    latitude: -6.9,
    longitude: 107.6,
    reactions: 0,
    isPrivate: isPrivate,
    captureMetadata: AnchorCaptureMetadata(
      altitudeMeters: 700,
      headingDegrees: 0,
      pitchDegrees: 0,
      rollDegrees: 0,
      gpsAccuracyMeters: gpsAccuracyMeters,
      anchorType: 'geospatial',
      captureSource: 'test',
    ),
  );
  return ARMemoryProjection(
    memory: memory,
    projection: JejakuAnchorProjection(
      anchor: memory.toJejakuGeoAnchor(),
      localPosition: const ARVector3(0, 0, -12),
      distanceMeters: distanceMeters,
      horizontalDistanceMeters: distanceMeters,
      bearingDegrees: bearingDegrees,
      relativeHeadingDegrees: 0,
      relativePitchDegrees: 0,
      alignmentX: 0,
      alignmentY: 0,
      isInFront: true,
      isWithinFov: visible,
      isWithinRange: true,
      assessment: const JejakuPlacementAssessment(
        quality: JejakuPlacementQuality.stable,
        score: 0.8,
      ),
    ),
  );
}

Widget _radar({
  required List<ARMemoryProjection> anchors,
  bool isExpanded = true,
  String? focusedMemoryId,
  Map<String, int> trailStopNumbers = const {},
  VoidCallback? onToggle,
  ValueChanged<ARMemoryProjection>? onFocus,
}) {
  return MaterialApp(
    home: Scaffold(
      body: Align(
        alignment: Alignment.topLeft,
        child: ARRadar(
          anchors: anchors,
          focusedMemoryId: focusedMemoryId,
          headingDegrees: 0,
          trailStopNumbers: trailStopNumbers,
          isExpanded: isExpanded,
          onToggle: onToggle ?? () {},
          onFocus: onFocus ?? (_) {},
        ),
      ),
    ),
  );
}

void main() {
  group('ARRadar', () {
    testWidgets('collapsed it is one button that expands it', (tester) async {
      var toggles = 0;
      await tester.pumpWidget(
        _radar(
          anchors: [_anchor()],
          isExpanded: false,
          onToggle: () => toggles++,
        ),
      );

      expect(find.byKey(const ValueKey('ar_anchor_radar')), findsNothing);
      await tester.tap(find.byTooltip('Show AR radar'));
      expect(toggles, 1);
    });

    testWidgets('expanded it counts the anchors in view', (tester) async {
      await tester.pumpWidget(
        _radar(
          anchors: [
            _anchor(id: 'a'),
            _anchor(id: 'b', visible: false, bearingDegrees: 90),
          ],
        ),
      );

      expect(find.byKey(const ValueKey('ar_anchor_radar')), findsOneWidget);
      expect(find.text('Anchor radar'), findsOneWidget);
      expect(find.text('1/2 anchors in view'), findsOneWidget);
      expect(find.byTooltip('Minimize AR radar'), findsOneWidget);
    });

    testWidgets('a wall trail is labelled as stops with numbered dots', (
      tester,
    ) async {
      await tester.pumpWidget(
        _radar(
          anchors: [_anchor(id: 'a'), _anchor(id: 'b', bearingDegrees: 90)],
          trailStopNumbers: const {'a': 1, 'b': 2},
        ),
      );

      expect(find.byKey(const ValueKey('ar_trail_radar')), findsOneWidget);
      expect(find.text('Trail radar'), findsOneWidget);
      expect(find.text('2/2 stops in view'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
    });

    testWidgets('names the focused anchor', (tester) async {
      await tester.pumpWidget(
        _radar(anchors: [_anchor(id: 'a')], focusedMemoryId: 'a'),
      );

      expect(find.text('Focused Frame a'), findsOneWidget);
      expect(find.text('Focused'), findsOneWidget);
    });

    testWidgets('tapping a dot focuses that anchor', (tester) async {
      final focused = <String>[];
      await tester.pumpWidget(
        _radar(
          anchors: [_anchor(id: 'a'), _anchor(id: 'b', bearingDegrees: 120)],
          onFocus: (anchor) => focused.add(anchor.memory.id),
        ),
      );

      await tester.tap(find.byKey(const ValueKey('ar_radar_dot_b')));
      expect(focused, ['b']);
    });

    testWidgets('dots are announced as buttons with a label', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _radar(
          anchors: [_anchor(id: 'a')],
          trailStopNumbers: const {'a': 3},
        ),
      );

      expect(
        find.bySemanticsLabel(RegExp('Focus Frame a, trail stop 3')),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('the legend only lists what is on the radar', (tester) async {
      await tester.pumpWidget(_radar(anchors: [_anchor(id: 'a')]));

      expect(find.text('You'), findsOneWidget);
      expect(find.text('Visible'), findsOneWidget);
      expect(find.text('Off-screen'), findsNothing);
      expect(find.text('Private'), findsNothing);
      expect(find.text('Calibration'), findsNothing);

      await tester.pumpWidget(
        _radar(
          anchors: [
            _anchor(id: 'a', isPrivate: true, visible: false),
            _anchor(id: 'b', gpsAccuracyMeters: 20),
          ],
        ),
      );

      expect(find.text('Off-screen'), findsOneWidget);
      expect(find.text('Private'), findsOneWidget);
      expect(find.text('Calibration'), findsOneWidget);
    });

    testWidgets('minimizing reports a toggle', (tester) async {
      var toggles = 0;
      await tester.pumpWidget(
        _radar(anchors: [_anchor()], onToggle: () => toggles++),
      );

      await tester.tap(find.byTooltip('Minimize AR radar'));
      expect(toggles, 1);
    });
  });
}
