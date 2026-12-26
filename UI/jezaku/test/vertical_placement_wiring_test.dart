import 'dart:math' as math;

import 'package:ar_engine/ar_engine.dart';
import 'package:ar_engine_testkit/ar_engine_testkit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/models/ar_memory_projection.dart';
import 'package:jejaku/features/ar_viewer/services/ar_memory_scene_sync_service.dart';
import 'package:jejaku/features/ar_viewer/services/viewer_geo.dart';
import 'package:jejaku/features/camera/models/capture_sensor_snapshot.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/models/frame_audience.dart';
import 'package:jejaku/features/remote_frames/models/remote_frame.dart';
import 'package:jejaku/features/remote_frames/services/remote_frame_mapper.dart';
import 'package:jezaku_ar/jezaku_ar.dart';

const _latitude = -6.9175;
const _longitude = 107.6191;

// About 20 m north of the viewer.
const _memoryLatitude = _latitude + 0.00018;

AnchorMemory _memory({
  required double altitude,
  double? altitudeAccuracy,
}) {
  return AnchorMemory(
    id: 'frame',
    title: 'Frame',
    caption: '',
    distanceLabel: '20 m N',
    capturedAgo: 'Today',
    locationLabel: 'Bandung',
    latitude: _memoryLatitude,
    longitude: _longitude,
    reactions: 0,
    captureMetadata: AnchorCaptureMetadata(
      altitudeMeters: altitude,
      altitudeAccuracyMeters: altitudeAccuracy,
      headingDegrees: 0,
      pitchDegrees: 0,
      rollDegrees: 0,
      gpsAccuracyMeters: 3,
      anchorType: 'Hybrid geo/orientation',
      captureSource: 'GPS + compass',
    ),
  );
}

JejakuViewerPose _pose({double altitude = 700, double? accuracy}) {
  return JejakuViewerPose(
    origin: JejakuGeoOrigin(
      latitude: _latitude,
      longitude: _longitude,
      altitudeMeters: altitude,
      altitudeAccuracyMeters: accuracy,
    ),
    headingDegrees: 0,
    pitchDegrees: 0,
    horizontalFovDegrees: 90,
    verticalFovDegrees: 60,
    maxDistanceMeters: 100,
  );
}

CaptureSensorSnapshot _snapshot({double? altitudeAccuracy}) {
  return CaptureSensorSnapshot(
    latitude: _latitude,
    longitude: _longitude,
    altitudeMeters: 700,
    altitudeAccuracyMeters: altitudeAccuracy,
    headingDegrees: 0,
    pitchDegrees: 0,
    rollDegrees: 0,
    gpsAccuracyMeters: 4,
    anchorType: 'test',
    captureSource: 'test',
  );
}

Map<String, Object?> _remote({
  Object? altitude = 712.0,
  Object? accuracy = 4.0,
  bool withAnchor = true,
}) {
  return <String, Object?>{
    'id': 'remote-1',
    'ownerId': 'someone-else',
    'position': <String, Object?>{
      'latitude': _memoryLatitude,
      'longitude': _longitude,
      if (altitude != null) 'altitudeMeters': altitude,
    },
    if (withAnchor)
      'anchor': <String, Object?>{'altitudeAccuracyMeters': accuracy},
    'visibility': 'public',
    'moderationStatus': 'approved',
  };
}

void main() {
  group('frames carry their height accuracy', () {
    test('an own frame passes its stored accuracy to the anchor', () {
      final anchor =
          _memory(altitude: 704, altitudeAccuracy: 2.5).toJejakuGeoAnchor();

      expect(anchor.altitudeAccuracyMeters, 2.5);
    });

    test('a frame stored without accuracy has none', () {
      expect(_memory(altitude: 704).toJejakuGeoAnchor().altitudeAccuracyMeters,
          isNull);
    });

    test("another person's frame reads the accuracy from its anchor", () {
      final frame = RemoteFrame.tryParse(_remote())!;

      expect(frame.altitudeMeters, 712);
      expect(frame.altitudeAccuracyMeters, 4);
      final memory = RemoteFrameMapper.toAnchorMemory(frame);
      expect(memory.captureMetadata.altitudeMeters, 712);
      expect(memory.captureMetadata.altitudeAccuracyMeters, 4);
      expect(memory.toJejakuGeoAnchor().altitudeAccuracyMeters, 4);
    });

    test('a missing or unusable accuracy is unknown, never guessed', () {
      for (final value in <Object?>[null, 0, -2, 'high', double.nan]) {
        final frame = RemoteFrame.tryParse(_remote(accuracy: value))!;

        expect(frame.altitudeAccuracyMeters, isNull, reason: '$value');
      }
      expect(
        RemoteFrame.tryParse(_remote(withAnchor: false))!
            .altitudeAccuracyMeters,
        isNull,
      );
    });

    test('a frame without a height has neither height nor accuracy', () {
      final frame = RemoteFrame.tryParse(_remote(altitude: null))!;
      final memory = RemoteFrameMapper.toAnchorMemory(frame);

      expect(frame.altitudeMeters, isNull);
      expect(memory.captureMetadata.altitudeMeters, 0);
      expect(memory.captureMetadata.altitudeAccuracyMeters, isNull);
    });

    test('a frame without a height is shown at the viewer, not 700 m below',
        () {
      final memory = RemoteFrameMapper.toAnchorMemory(
        RemoteFrame.tryParse(_remote(altitude: null))!,
      );

      final raw = const JejakuViewProjector()
          .projectAnchor(viewerPose: _pose(), anchor: memory.toJejakuGeoAnchor())
          .localPosition
          .y;
      final shown = projectAnchorMemories(
        memories: [memory],
        viewerPose: _pose(),
        onlyInRange: false,
      ).single.projection.localPosition.y;

      expect(raw, closeTo(-700, 1e-6));
      expect(shown, closeTo(0, 1e-9));
    });

    test('RemoteFrame can be built without an accuracy', () {
      final frame = RemoteFrame(
        id: 'a',
        ownerId: 'b',
        latitude: 1,
        longitude: 2,
        audience: FrameAudience.public,
        distanceMeters: null,
      );

      expect(frame.altitudeAccuracyMeters, isNull);
    });
  });

  group('the viewer origin carries its height accuracy', () {
    test('a snapshot with a reported accuracy gives an origin with it', () {
      final origin = ViewerGeo.originFor(
        _snapshot(altitudeAccuracy: 3),
        fallback: const JejakuGeoOrigin(latitude: 1, longitude: 2),
      );

      expect(origin.altitudeAccuracyMeters, 3);
    });

    test('a snapshot without one gives an origin without one', () {
      final origin = ViewerGeo.originFor(
        _snapshot(),
        fallback: const JejakuGeoOrigin(latitude: 1, longitude: 2),
      );

      expect(origin.altitudeAccuracyMeters, isNull);
    });

    test('reported() keeps only finite positive accuracies', () {
      expect(ViewerGeo.reported(3.5), 3.5);
      for (final bad in <double>[0, -1, double.nan, double.infinity]) {
        expect(ViewerGeo.reported(bad), isNull, reason: '$bad');
      }
    });

    test('heightOr() falls back only for a height that is not finite', () {
      const fallback = JejakuGeoOrigin(
        latitude: 1,
        longitude: 2,
        altitudeMeters: 650,
      );

      expect(ViewerGeo.heightOr(712, fallback), 712);
      expect(ViewerGeo.heightOr(0, fallback), 0);
      expect(ViewerGeo.heightOr(double.nan, fallback), 650);
      expect(ViewerGeo.heightOr(double.infinity, fallback), 650);
    });
  });

  group('the viewer projection applies the vertical policy', () {
    test('without accuracies a frame 10 m up is drawn at the viewer level', () {
      final memory = _memory(altitude: 710);

      final shown = projectAnchorMemories(
        memories: [memory],
        viewerPose: _pose(),
      ).single.projection.localPosition.y;
      final raw = const JejakuViewProjector()
          .projectAnchor(viewerPose: _pose(), anchor: memory.toJejakuGeoAnchor())
          .localPosition
          .y;

      expect(raw, closeTo(10, 1e-6));
      expect(shown, closeTo(0, 1e-9));
    });

    test('with two good fixes most of a real difference is kept', () {
      final shown = projectAnchorMemories(
        memories: [_memory(altitude: 704, altitudeAccuracy: 1)],
        viewerPose: _pose(accuracy: 1),
      ).single.projection.localPosition.y;

      expect(shown, closeTo(4 - math.sqrt(2), 1e-9));
    });

    test('each projection carries how far its height can be trusted', () {
      final cache = ARMemoryProjectionCache();
      final memory = _memory(altitude: 704, altitudeAccuracy: 1);

      final plain = projectAnchorMemories(
        memories: [memory],
        viewerPose: _pose(),
      ).single.verticalPlacement!;
      final cached = projectAnchorMemories(
        memories: [memory],
        viewerPose: _pose(accuracy: 1),
        cache: cache,
      ).single.verticalPlacement!;
      final withoutPolicy = projectAnchorMemories(
        memories: [memory],
        viewerPose: _pose(),
        projector: const JejakuViewProjector(),
      ).single.verticalPlacement;

      // One side reports 1 m, the other nothing (assumed 10 m).
      expect(plain.accuracyKnown, isFalse);
      expect(plain.quality, ARVerticalPlacementQuality.unreliable);
      expect(cached.accuracyKnown, isTrue);
      expect(cached.quality, ARVerticalPlacementQuality.trusted);
      expect(withoutPolicy, isNull);
    });

    test('the cache notices a change of the viewer accuracy', () {
      final cache = ARMemoryProjectionCache();
      final memory = _memory(altitude: 704, altitudeAccuracy: 1);

      double yAt(double accuracy) => projectAnchorMemories(
            memories: [memory],
            viewerPose: _pose(accuracy: accuracy),
            cache: cache,
          ).single.projection.localPosition.y;

      expect(yAt(1), closeTo(4 - math.sqrt(2), 1e-9));
      // Same position and altitude, a much worse height fix: now noise.
      expect(yAt(20), closeTo(0, 1e-9));
    });
  });

  group('the native scene uses the same placement', () {
    late ArEngineTestHarness arHarness;

    setUp(() {
      arHarness = ArEngineTestHarness.install();
    });

    tearDown(() {
      arHarness.restore();
    });

    const origin = JejakuGeoOrigin(
      latitude: _latitude,
      longitude: _longitude,
      altitudeMeters: 700,
    );

    Future<double> placedHeight({
      required bool preferNative,
      ARMemorySceneSyncService service = const ARMemorySceneSyncService(),
    }) async {
      final controller = await ARController.create(const ARSessionConfig());
      final scene = JejakuMemoryARScene(
        controller: controller,
        preferNativeGeospatialAnchors: preferNative,
      );
      await service.sync(
        scene: scene,
        origin: origin,
        memories: [_memory(altitude: 710)],
      );
      final platform = arHarness.platform;
      final height = preferNative
          ? platform.geospatialAnchorRequests.single.altitudeMeters
          : platform.anchors.values.single.pose.position.y;
      await controller.dispose();
      return height;
    }

    test('frames placed from the GPS position follow the policy', () async {
      expect(await placedHeight(preferNative: false), closeTo(0, 1e-9));
    });

    test('a service without a policy keeps the raw difference', () async {
      final height = await placedHeight(
        preferNative: false,
        service: const ARMemorySceneSyncService(
          geoProjector: JejakuGeoProjector(),
        ),
      );

      expect(height, closeTo(10, 1e-9));
    });

    test('native geospatial anchors keep the stored absolute altitude',
        () async {
      expect(await placedHeight(preferNative: true), 710);
    });
  });
}
