import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/models/ar_memory_projection.dart';
import 'package:jejaku/features/ar_viewer/widgets/focused_anchor_panel.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/virtual_wall/models/ar_wall.dart';
import 'package:jezaku_ar/jezaku_ar.dart';
import 'package:material_ui/material_ui.dart';

ARMemoryProjection _anchor({
  String title = 'Old town frame',
  double gpsAccuracyMeters = 3,
  double correctionEastMeters = 0,
  JejakuPlacementQuality quality = JejakuPlacementQuality.stable,
  ARVerticalPlacement? verticalPlacement,
}) {
  final memory = AnchorMemory(
    id: 'a',
    title: title,
    caption: '',
    distanceLabel: '12 m',
    capturedAgo: 'today',
    locationLabel: 'Bandung',
    latitude: -6.9,
    longitude: 107.6,
    reactions: 0,
    captureMetadata: AnchorCaptureMetadata(
      altitudeMeters: 700,
      headingDegrees: 0,
      pitchDegrees: 0,
      rollDegrees: 0,
      gpsAccuracyMeters: gpsAccuracyMeters,
      anchorType: 'geospatial',
      captureSource: 'test',
      correctionEastMeters: correctionEastMeters,
    ),
  );
  return ARMemoryProjection(
    memory: memory,
    projection: JejakuAnchorProjection(
      anchor: memory.toJejakuGeoAnchor(),
      localPosition: const ARVector3(0, 0, -12),
      distanceMeters: 12,
      horizontalDistanceMeters: 12,
      bearingDegrees: 0,
      relativeHeadingDegrees: 0,
      relativePitchDegrees: 0,
      alignmentX: 0,
      alignmentY: 0,
      isInFront: true,
      isWithinFov: true,
      isWithinRange: true,
      assessment: JejakuPlacementAssessment(quality: quality, score: 0.8),
    ),
    verticalPlacement: verticalPlacement,
  );
}

ARWall _wall(String id, {bool isPublic = true}) {
  return ARWall(
    id: id,
    title: 'Wall $id',
    description: '',
    distanceLabel: '5 m',
    memberCount: 1,
    itemCount: 0,
    isPublic: isPublic,
    isActive: true,
    items: const [],
  );
}

Widget _panel({
  required ARMemoryProjection anchor,
  List<ARWall> linkedWalls = const [],
  VoidCallback? onOpenPhoto,
  ValueChanged<ARWall>? onOpenWall,
  VoidCallback? onRecenter,
  VoidCallback? onDetails,
  VoidCallback? onCalibrate,
  VoidCallback? onRehang,
  VoidCallback? onChangeFrame,
}) {
  return MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: FocusedAnchorPanel(
          anchor: anchor,
          linkedWalls: linkedWalls,
          onOpenPhoto: onOpenPhoto ?? () {},
          onOpenWall: onOpenWall ?? (_) {},
          onRecenter: onRecenter ?? () {},
          onDetails: onDetails,
          onCalibrate: onCalibrate,
          onRehang: onRehang,
          onChangeFrame: onChangeFrame,
        ),
      ),
    ),
  );
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey(key));
  await tester.ensureVisible(finder);
  await tester.tap(finder);
}

Future<void> _tapText(WidgetTester tester, String text) async {
  final finder = find.text(text);
  await tester.ensureVisible(finder);
  await tester.tap(finder);
}

void main() {
  group('FocusedAnchorPanel', () {
    testWidgets('shows the frame title, pills and projection guidance', (
      tester,
    ) async {
      final anchor = _anchor();
      await tester.pumpWidget(_panel(anchor: anchor));

      expect(find.text('Focused anchor'), findsOneWidget);
      expect(find.text('Old town frame'), findsOneWidget);
      expect(find.text(anchor.projection.distanceLabel), findsOneWidget);
      expect(find.text(anchor.projection.directionLabel), findsOneWidget);
      expect(find.text(anchor.memory.anchorHealthLabel), findsOneWidget);
      expect(find.text(anchor.projection.assessment.label), findsOneWidget);
      expect(find.byTooltip('Distance to focused anchor'), findsOneWidget);
      expect(find.byTooltip('Direction to focused anchor'), findsOneWidget);
      expect(find.byTooltip('Anchor health'), findsOneWidget);
      expect(
        find.textContaining('Projection is currently stable'),
        findsOneWidget,
      );
    });

    testWidgets('words the guidance for every placement quality', (
      tester,
    ) async {
      const expected = {
        JejakuPlacementQuality.stable: 'Projection is currently stable',
        JejakuPlacementQuality.usable: 'Projection is usable but approximate',
        JejakuPlacementQuality.needsCalibration: 'Placement needs calibration',
        JejakuPlacementQuality.unreliable: 'Placement is unreliable',
      };
      for (final entry in expected.entries) {
        await tester.pumpWidget(_panel(anchor: _anchor(quality: entry.key)));
        expect(find.textContaining(entry.value), findsOneWidget);
      }
    });

    testWidgets('a visitor sees only the photo and recenter actions', (
      tester,
    ) async {
      var photo = 0;
      var recenter = 0;
      await tester.pumpWidget(
        _panel(
          anchor: _anchor(),
          onOpenPhoto: () => photo++,
          onRecenter: () => recenter++,
        ),
      );

      expect(find.text('Details'), findsNothing);
      expect(find.text('Change frame'), findsNothing);
      expect(
        find.byKey(const ValueKey('focused_anchor_rehang_prompt')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('focused_anchor_calibration_line')),
        findsNothing,
      );

      await _tapKey(tester, 'focused_anchor_photo_button');
      await _tapText(tester, 'Recenter');
      expect(photo, 1);
      expect(recenter, 1);
    });

    testWidgets('an owner can open details and change the frame', (
      tester,
    ) async {
      var details = 0;
      var change = 0;
      await tester.pumpWidget(
        _panel(
          anchor: _anchor(),
          onDetails: () => details++,
          onChangeFrame: () => change++,
        ),
      );

      await _tapText(tester, 'Details');
      await _tapKey(tester, 'focused_anchor_change_frame_button');
      expect(details, 1);
      expect(change, 1);
      expect(find.text('Recenter'), findsOneWidget);
    });

    testWidgets('keeps details and recenter reachable on a narrow panel', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 320,
                child: SingleChildScrollView(
                  child: FocusedAnchorPanel(
                    anchor: _anchor(),
                    linkedWalls: const [],
                    onOpenPhoto: () {},
                    onOpenWall: (_) {},
                    onRecenter: () {},
                    onDetails: () {},
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.byType(Wrap), findsWidgets);
      expect(find.text('Details'), findsOneWidget);
      expect(find.text('Recenter'), findsOneWidget);
    });

    testWidgets('offers to re-hang a GPS-placed frame', (tester) async {
      var rehang = 0;
      await tester.pumpWidget(
        _panel(anchor: _anchor(), onRehang: () => rehang++),
      );

      expect(
        find.byKey(const ValueKey('focused_anchor_rehang_prompt')),
        findsOneWidget,
      );
      expect(find.textContaining('Placed from GPS'), findsOneWidget);
      await _tapKey(tester, 'focused_anchor_rehang_button');
      expect(rehang, 1);
    });

    testWidgets('lists linked walls and opens the tapped one', (tester) async {
      final opened = <String>[];
      await tester.pumpWidget(
        _panel(
          anchor: _anchor(),
          linkedWalls: [_wall('w1'), _wall('w2', isPublic: false)],
          onOpenWall: (wall) => opened.add(wall.id),
        ),
      );

      expect(
        find.byKey(const ValueKey('ar_linked_walls_label')),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.public), findsOneWidget);
      expect(find.byIcon(Icons.group), findsOneWidget);
      await _tapKey(tester, 'ar_linked_wall_w2');
      expect(opened, ['w2']);
    });

    testWidgets('hides the walls section when none are linked', (tester) async {
      await tester.pumpWidget(_panel(anchor: _anchor()));

      expect(
        find.byKey(const ValueKey('ar_linked_walls_label')),
        findsNothing,
      );
    });

    testWidgets('shows the calibration line for an owner when drift is high', (
      tester,
    ) async {
      var calibrate = 0;
      await tester.pumpWidget(
        _panel(
          anchor: _anchor(gpsAccuracyMeters: 20),
          onCalibrate: () => calibrate++,
        ),
      );

      expect(
        find.byKey(const ValueKey('focused_anchor_calibration_line')),
        findsOneWidget,
      );
      expect(find.text('GPS drift high'), findsOneWidget);
      expect(find.text('Move near open sky for better GPS.'), findsOneWidget);
      await _tapKey(tester, 'focused_anchor_adjust_calibration_button');
      expect(calibrate, 1);
    });

    testWidgets('reports an active manual correction instead of the drift', (
      tester,
    ) async {
      await tester.pumpWidget(
        _panel(
          anchor: _anchor(gpsAccuracyMeters: 20, correctionEastMeters: 1.5),
          onCalibrate: () {},
        ),
      );

      expect(find.text('Manual correction active'), findsOneWidget);
      expect(find.textContaining('Correction E 1.5 m'), findsOneWidget);
    });

    testWidgets('no calibration line when the frame is well placed', (
      tester,
    ) async {
      await tester.pumpWidget(_panel(anchor: _anchor(), onCalibrate: () {}));

      expect(
        find.byKey(const ValueKey('focused_anchor_calibration_line')),
        findsNothing,
      );
    });

    testWidgets('no calibration line for a visitor even when drift is high', (
      tester,
    ) async {
      await tester.pumpWidget(_panel(anchor: _anchor(gpsAccuracyMeters: 20)));

      expect(
        find.byKey(const ValueKey('focused_anchor_calibration_line')),
        findsNothing,
      );
    });
  });

  group('height hint', () {
    const policy = ARVerticalPlacementPolicy();
    const hint = ValueKey('ar_focused_height_hint');

    ARVerticalPlacement placement({
      double anchor = 710,
      double? anchorAccuracy,
      double? viewerAccuracy,
    }) {
      return policy.resolve(
        anchorAltitudeMeters: anchor,
        anchorAccuracyMeters: anchorAccuracy,
        viewerAltitudeMeters: 700,
        viewerAccuracyMeters: viewerAccuracy,
      );
    }

    testWidgets('a rough height says how far off it may be', (tester) async {
      await tester.pumpWidget(
        _panel(anchor: _anchor(verticalPlacement: placement())),
      );

      // Neither accuracy reported: assumed 10 m each, combined about 14 m.
      expect(find.byKey(hint), findsOneWidget);
      expect(
        find.text('Height is approximate (about ±14 m).'),
        findsOneWidget,
      );
    });

    testWidgets('a frame with no height says it is shown at your level', (
      tester,
    ) async {
      await tester.pumpWidget(
        _panel(anchor: _anchor(verticalPlacement: placement(anchor: 0))),
      );

      expect(
        find.text('This frame has no recorded height, so it is shown at '
            'your level.'),
        findsOneWidget,
      );
    });

    testWidgets('a trusted height shows no hint', (tester) async {
      await tester.pumpWidget(
        _panel(
          anchor: _anchor(
            verticalPlacement: placement(
              anchorAccuracy: 1,
              viewerAccuracy: 1,
            ),
          ),
        ),
      );

      expect(find.byKey(hint), findsNothing);
    });

    testWidgets('no vertical policy shows no hint', (tester) async {
      await tester.pumpWidget(_panel(anchor: _anchor()));

      expect(find.byKey(hint), findsNothing);
    });
  });
}
