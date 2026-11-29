import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/models/ar_memory_projection.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_placement_quality_color.dart';
import 'package:jejaku/features/ar_viewer/widgets/ar_anchor_sheet.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jezaku_ar/jezaku_ar.dart';
import 'package:material_ui/material_ui.dart';

ARMemoryProjection _anchor(
  String id, {
  String? title,
  double gpsAccuracyMeters = 3,
  bool isPrivate = false,
  JejakuPlacementQuality quality = JejakuPlacementQuality.stable,
  double distanceMeters = 12,
  bool visible = true,
}) {
  final memory = AnchorMemory(
    id: id,
    title: title ?? 'Frame $id',
    caption: '',
    distanceLabel: '${distanceMeters.round()} m',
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
      bearingDegrees: 0,
      relativeHeadingDegrees: 0,
      relativePitchDegrees: 0,
      alignmentX: 0,
      alignmentY: 0,
      isInFront: true,
      isWithinFov: visible,
      isWithinRange: true,
      assessment: JejakuPlacementAssessment(quality: quality, score: 0.8),
    ),
  );
}

Widget _host(Widget child) {
  return MaterialApp(home: Scaffold(body: child));
}

Widget _sheet({
  required List<ARMemoryProjection> anchors,
  String? focusedMemoryId,
  bool isWallTrail = false,
  String? journeyTitle,
  ValueChanged<ARMemoryProjection>? onFocusAnchor,
}) {
  return _host(
    ARAnchorSheet(
      anchors: anchors,
      focusedMemoryId: focusedMemoryId,
      isWallTrail: isWallTrail,
      journeyTitle: journeyTitle,
      onFocusAnchor: onFocusAnchor ?? (_) {},
    ),
  );
}

void main() {
  group('ARAnchorSheet', () {
    testWidgets('lists projected anchors without trail chrome', (tester) async {
      await tester.pumpWidget(
        _sheet(anchors: [_anchor('a'), _anchor('b', title: 'Old town')]),
      );

      expect(find.text('Projected anchors'), findsOneWidget);
      expect(find.byKey(const ValueKey('ar_trail_sheet_count')), findsNothing);
      expect(find.text('Frame a'), findsOneWidget);
      expect(find.text('Old town'), findsOneWidget);
      expect(find.textContaining('Stop '), findsNothing);
    });

    testWidgets('wall trail shows a stop count, title and numbered stops', (
      tester,
    ) async {
      await tester.pumpWidget(
        _sheet(
          anchors: [_anchor('a'), _anchor('b')],
          isWallTrail: true,
          journeyTitle: 'Sunday walk',
        ),
      );

      expect(find.text('Wall trail stops'), findsOneWidget);
      expect(find.text('2 stops'), findsOneWidget);
      expect(find.text('Sunday walk'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('ar_trail_stop_marker_a')),
        findsOneWidget,
      );
      expect(find.textContaining('Stop 1 • '), findsOneWidget);
      expect(find.textContaining('Stop 2 • '), findsOneWidget);
    });

    testWidgets('journey title is hidden outside a wall trail', (tester) async {
      await tester.pumpWidget(
        _sheet(anchors: [_anchor('a')], journeyTitle: 'Sunday walk'),
      );

      expect(find.text('Sunday walk'), findsNothing);
    });

    testWidgets('tapping a row reports that anchor', (tester) async {
      final tapped = <String>[];
      await tester.pumpWidget(
        _sheet(
          anchors: [_anchor('a'), _anchor('b')],
          onFocusAnchor: (anchor) => tapped.add(anchor.memory.id),
        ),
      );

      await tester.tap(find.text('Frame b'));

      expect(tapped, ['b']);
    });
  });

  group('ARProjectedAnchorTile', () {
    Future<void> pump(
      WidgetTester tester,
      ARMemoryProjection anchor, {
      bool isFocused = false,
    }) {
      return tester.pumpWidget(
        _host(
          ARProjectedAnchorTile(
            anchor: anchor,
            isFocused: isFocused,
            stopNumber: null,
            onFocus: () {},
          ),
        ),
      );
    }

    testWidgets('shows distance and confidence in the subtitle', (
      tester,
    ) async {
      await pump(tester, _anchor('a', distanceMeters: 12));

      expect(find.textContaining('12 m'), findsOneWidget);
      expect(find.textContaining('80%'), findsOneWidget);
    });

    testWidgets('the focused row says so in words', (tester) async {
      await pump(tester, _anchor('a'), isFocused: true);

      expect(find.text('Focused'), findsOneWidget);
    });

    testWidgets('a private frame shows a lock', (tester) async {
      await pump(tester, _anchor('a', isPrivate: true));

      expect(find.byIcon(Icons.lock), findsOneWidget);
    });

    testWidgets('a frame needing calibration offers Calibrate', (tester) async {
      await pump(tester, _anchor('a', gpsAccuracyMeters: 20));

      expect(find.text('Calibrate'), findsOneWidget);
      expect(find.textContaining('Needs calibration'), findsOneWidget);
    });

    testWidgets('an out-of-view frame uses the navigation icon', (
      tester,
    ) async {
      await pump(tester, _anchor('a', visible: false));

      expect(find.byIcon(Icons.navigation), findsOneWidget);
      expect(find.byIcon(Icons.center_focus_strong), findsNothing);
    });
  });

  group('showARAnchorSheet', () {
    testWidgets('choosing a row closes the sheet, then focuses the anchor', (
      tester,
    ) async {
      final focused = <String>[];
      await tester.pumpWidget(
        _host(
          Builder(
            builder: (context) => TextButton(
              onPressed: () => showARAnchorSheet(
                context,
                anchors: [_anchor('a'), _anchor('b')],
                focusedMemoryId: null,
                isWallTrail: false,
                onFocusAnchor: (anchor) => focused.add(anchor.memory.id),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('Projected anchors'), findsOneWidget);

      await tester.tap(find.text('Frame a'));
      await tester.pumpAndSettle();

      expect(focused, ['a']);
      expect(find.text('Projected anchors'), findsNothing);
    });
  });

  group('arPlacementQualityColor', () {
    test('gives each quality grade its own accent', () {
      final colors = {
        for (final quality in JejakuPlacementQuality.values)
          quality: arPlacementQualityColor(quality),
      };

      expect(colors.values.toSet(), hasLength(colors.length));
      expect(
        colors[JejakuPlacementQuality.stable],
        Colors.greenAccent.shade100,
      );
      expect(
        colors[JejakuPlacementQuality.unreliable],
        Colors.redAccent.shade100,
      );
    });
  });
}
