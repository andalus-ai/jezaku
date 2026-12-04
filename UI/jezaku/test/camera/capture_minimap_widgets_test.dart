import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/camera/models/capture_minimap_dot.dart';
import 'package:jejaku/features/camera/models/capture_sensor_snapshot.dart';
import 'package:jejaku/features/camera/presentation/capture_minimap_filter.dart';
import 'package:jejaku/features/camera/widgets/camera_grid.dart';
import 'package:jejaku/features/camera/widgets/capture_minimap.dart';
import 'package:jejaku/features/camera/widgets/capture_minimap_dot_sheet.dart';
import 'package:jejaku/features/camera/widgets/capture_minimap_trail_preview.dart';
import 'package:jejaku/features/camera/widgets/capture_telemetry.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:material_ui/material_ui.dart';

const _snapshot = CaptureSensorSnapshot(
  latitude: -6.9175,
  longitude: 107.6191,
  altitudeMeters: 714.2,
  headingDegrees: 90,
  pitchDegrees: -2,
  rollDegrees: 0.4,
  gpsAccuracyMeters: 3.2,
  anchorType: 'Hybrid geo/orientation',
  captureSource: 'GPS + compass + gyro',
);

AnchorMemory _anchor(String id, {required String distance, bool isPrivate = false}) {
  return AnchorMemory(
    id: id,
    title: 'Memory $id',
    caption: 'Caption $id',
    distanceLabel: distance,
    capturedAgo: 'Just now',
    locationLabel: 'Place $id',
    latitude: -6.9175,
    longitude: 107.6191,
    reactions: 0,
    isPrivate: isPrivate,
    captureMetadata: const AnchorCaptureMetadata(
      altitudeMeters: 714.2,
      headingDegrees: 245,
      pitchDegrees: -2,
      rollDegrees: 0.4,
      gpsAccuracyMeters: 3.2,
      anchorType: 'Hybrid geo/orientation',
      captureSource: 'GPS + compass + gyro',
    ),
  );
}

CaptureMinimapDot _dot(String id, {double distance = 12}) {
  return CaptureMinimapDot(
    memoryId: id,
    title: 'Memory $id',
    caption: 'Caption $id',
    locationLabel: 'Place $id',
    anchorHealthLabel: 'Healthy',
    latitude: -6.9175,
    longitude: 107.6191,
    distanceMeters: distance,
    bearingDegrees: 90,
    isPrivate: false,
    needsCalibrationReview: false,
    hasArExperience: true,
    hasMediaAttachment: false,
  );
}

Future<void> _pumpTall(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: Align(alignment: Alignment.topLeft, child: child)),
    ),
  );
}

Widget _minimap({
  bool isExpanded = true,
  CaptureMinimapFilter filter = CaptureMinimapFilter.all,
  List<AnchorMemory>? anchors,
  ValueChanged<CaptureMinimapFilter>? onFilterChanged,
  VoidCallback? onToggle,
  ValueChanged<List<CaptureMinimapDot>>? onStartTrail,
}) {
  return CaptureMinimap(
    snapshot: _snapshot,
    anchors: anchors ??
        [
          _anchor('near', distance: '7 m'),
          _anchor('far', distance: '40 m', isPrivate: true),
        ],
    wallLinkedMemoryIds: const {},
    wallTitlesByMemoryId: const {},
    isExpanded: isExpanded,
    selectedFilter: filter,
    onFilterChanged: onFilterChanged ?? (_) {},
    onToggle: onToggle ?? () {},
    onStartTrail: onStartTrail ?? (_) {},
  );
}

void main() {
  group('CaptureMinimap', () {
    testWidgets('collapsed it is one button that expands it', (tester) async {
      var toggled = 0;
      await _pumpTall(
        tester,
        _minimap(isExpanded: false, onToggle: () => toggled++),
      );

      expect(find.byTooltip('Show minimap'), findsOneWidget);
      expect(find.text('Nearby media'), findsNothing);

      await tester.tap(find.byTooltip('Show minimap'));
      expect(toggled, 1);
    });

    testWidgets('expanded it names the nearest memory and counts dots',
        (tester) async {
      await _pumpTall(tester, _minimap());

      expect(find.text('Nearby media'), findsOneWidget);
      expect(find.text('2 in range'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('minimap_nearest_dot_label')),
        findsOneWidget,
      );
      expect(find.textContaining('Nearest Memory near'), findsOneWidget);
      expect(find.byTooltip('Minimize minimap'), findsOneWidget);
    });

    testWidgets('a filter chip reports the chosen filter', (tester) async {
      CaptureMinimapFilter? chosen;
      await _pumpTall(
        tester,
        _minimap(onFilterChanged: (filter) => chosen = filter),
      );

      final chip = find.byKey(const ValueKey('minimap_filter_privateAnchors'));
      await tester.ensureVisible(chip);
      await tester.tap(chip);
      expect(chosen, CaptureMinimapFilter.privateAnchors);
    });

    testWidgets('says so when the filter keeps no dots', (tester) async {
      await _pumpTall(
        tester,
        _minimap(
          filter: CaptureMinimapFilter.qualityIssues,
          anchors: [_anchor('near', distance: '7 m')],
        ),
      );

      expect(find.text('No dots match this filter'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('minimap_start_ar_trail_button')),
        findsNothing,
      );
    });

    testWidgets('two dots offer a trail that starts after confirming',
        (tester) async {
      List<CaptureMinimapDot>? started;
      await _pumpTall(
        tester,
        _minimap(onStartTrail: (dots) => started = dots),
      );

      await tester.tap(
        find.byKey(const ValueKey('minimap_start_ar_trail_button')),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey('minimap_confirm_ar_trail_button')),
      );
      await tester.pumpAndSettle();

      expect(started?.map((d) => d.memoryId), ['near', 'far']);
    });
  });

  group('minimap sheets', () {
    Future<void> openFrom(
      WidgetTester tester,
      void Function(BuildContext context) open,
    ) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => open(context),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    testWidgets('the dot sheet shows the dot, its walls and shortcuts',
        (tester) async {
      await openFrom(
        tester,
        (context) => showMinimapDotPreview(
          context,
          dot: _dot('near'),
          wallTitles: const ['Garden wall'],
          headingDegrees: 90,
        ),
      );

      expect(find.text('Memory near'), findsOneWidget);
      expect(find.text('Garden wall'), findsOneWidget);
      expect(find.text('Open details'), findsOneWidget);
      expect(find.text('View AR'), findsOneWidget);
    });

    testWidgets('the trail sheet lists the stops of the route',
        (tester) async {
      await openFrom(
        tester,
        (context) => showMinimapTrailPreview(
          context,
          dots: [_dot('a', distance: 5), _dot('b', distance: 30)],
          summary: null,
          wallRouteLabel: null,
          wallTitlesByMemoryId: const {},
          onStartTrail: (_) {},
        ),
      );

      expect(find.text('Stop 1 Memory a'), findsOneWidget);
      expect(find.text('Stop 2 Memory b'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('trail_preview_stop_a')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('minimap_confirm_ar_trail_button')),
        findsOneWidget,
      );
    });
  });

  group('CameraGrid and LevelIndicator', () {
    testWidgets('draw without taking taps', (tester) async {
      await _pumpTall(
        tester,
        const SizedBox(
          width: 300,
          height: 300,
          child: Stack(
            children: [
              Positioned.fill(child: CameraGrid()),
              Positioned(left: 0, right: 0, top: 150, child: LevelIndicator()),
            ],
          ),
        ),
      );

      expect(find.byType(CameraGrid), findsOneWidget);
      expect(find.byType(LevelIndicator), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('CaptureTelemetry', () {
    testWidgets('shows the sensor readout and the readiness panel',
        (tester) async {
      await _pumpTall(
        tester,
        const CaptureTelemetry(snapshot: _snapshot, statusLabel: 'Ready'),
      );

      expect(find.text('Lat/Long'), findsOneWidget);
      expect(find.text(_snapshot.locationLabel), findsOneWidget);
      expect(
        find.byKey(const ValueKey('capture_readiness_panel')),
        findsOneWidget,
      );
    });
  });
}
