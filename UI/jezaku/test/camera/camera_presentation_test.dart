import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/camera/models/capture_minimap_dot.dart';
import 'package:jejaku/features/camera/models/capture_sensor_snapshot.dart';
import 'package:jejaku/features/camera/presentation/camera_presentation.dart';
import 'package:jejaku/features/camera/states/capture_session_provider.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/trails/models/ar_trail_session.dart';
import 'package:jejaku/features/virtual_wall/models/ar_wall.dart';

const _calibrate = CaptureSensorSnapshot(
  latitude: -6.9175,
  longitude: 107.6191,
  altitudeMeters: 714.2,
  headingDegrees: double.nan,
  pitchDegrees: 13,
  rollDegrees: 7,
  gpsAccuracyMeters: 12.4,
  anchorType: 'Hybrid geo/orientation',
  captureSource: 'GPS + compass + gyro',
);

const _steadySensors = CaptureSensorSnapshot(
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

CaptureMinimapDot _dot(String id) {
  return CaptureMinimapDot(
    memoryId: id,
    title: id,
    caption: '',
    locationLabel: '',
    anchorHealthLabel: '',
    latitude: -6.9175,
    longitude: 107.6191,
    distanceMeters: 10,
    bearingDegrees: 0,
    isPrivate: false,
    needsCalibrationReview: false,
    hasArExperience: false,
    hasMediaAttachment: false,
  );
}

ARWall _wall(String title, List<String> memoryIds) {
  return ARWall(
    id: title,
    title: title,
    description: '',
    distanceLabel: '',
    memberCount: 0,
    itemCount: memoryIds.length,
    isPublic: false,
    isActive: true,
    items: const [],
    linkedMemoryIds: memoryIds,
  );
}

AnchorMemory _memory(String id, {double latitude = -6.9174}) {
  return AnchorMemory(
    id: id,
    title: id,
    caption: '',
    distanceLabel: '',
    capturedAgo: '',
    locationLabel: '',
    latitude: latitude,
    longitude: 107.6192,
    reactions: 0,
    captureMetadata: const AnchorCaptureMetadata(
      altitudeMeters: 714,
      headingDegrees: 45,
      pitchDegrees: 0,
      rollDegrees: 0,
      gpsAccuracyMeters: 3,
      anchorType: 'geospatial',
      captureSource: 'device',
    ),
  );
}

void main() {
  group('CameraCockpitState', () {
    test('opening the cockpit with no assist turns the level on', () {
      final opened = const CameraCockpitState().toggled();

      expect(opened.isVisible, isTrue);
      expect(opened.isLevelVisible, isTrue);
      expect(opened.isGridVisible, isFalse);
    });

    test('opening the cockpit keeps the assists already chosen', () {
      final opened = const CameraCockpitState(isGridVisible: true).toggled();

      expect(opened.isVisible, isTrue);
      expect(opened.isGridVisible, isTrue);
      expect(opened.isLevelVisible, isFalse);
    });

    test('closing the cockpit leaves the assist choices alone', () {
      final closed = const CameraCockpitState(
        isVisible: true,
        isLevelVisible: true,
      ).toggled();

      expect(closed.isVisible, isFalse);
      expect(closed.isLevelVisible, isTrue);
    });

    test('toggling twice returns to a closed cockpit with the level chosen', () {
      final twice = const CameraCockpitState().toggled().toggled();

      expect(twice.isVisible, isFalse);
      expect(twice.isLevelVisible, isTrue);
    });
  });

  group('walls', () {
    test('titles are collected per linked memory, in wall order', () {
      final titles = wallTitlesByMemoryId([
        _wall('Courtyard', ['a', 'b']),
        _wall('Library', ['b']),
      ]);

      expect(titles['a'], ['Courtyard']);
      expect(titles['b'], ['Courtyard', 'Library']);
      expect(titles['c'], isNull);
    });

    test('a route needs two stops and a wall to be named', () {
      final titles = {
        'a': ['Courtyard'],
        'b': ['Courtyard'],
      };

      expect(
        wallRouteLabelFor(dots: [_dot('a')], wallTitlesByMemoryId: titles),
        isNull,
      );
      expect(
        wallRouteLabelFor(
          dots: [_dot('x'), _dot('y')],
          wallTitlesByMemoryId: titles,
        ),
        isNull,
      );
      expect(
        wallRouteLabelFor(
          dots: [_dot('a'), _dot('b')],
          wallTitlesByMemoryId: titles,
        ),
        'Courtyard',
      );
    });

    test('the wall with most stops names the route, others are counted', () {
      final titles = {
        'a': ['Courtyard', 'Library'],
        'b': ['Courtyard'],
        'c': ['Courtyard', 'Gate'],
      };

      expect(
        wallRouteLabelFor(
          dots: [_dot('a'), _dot('b'), _dot('c')],
          wallTitlesByMemoryId: titles,
        ),
        'Courtyard + 2 walls',
      );
      expect(
        wallRouteLabelFor(
          dots: [_dot('a'), _dot('c')],
          wallTitlesByMemoryId: {
            'a': ['Library'],
            'c': ['Gate'],
          },
        ),
        'Gate + 1 wall',
      );
    });
  });

  group('captureTrailSessionFor', () {
    test('is null when there are no stops', () {
      expect(
        captureTrailSessionFor(dots: const [], wallTitlesByMemoryId: const {}),
        isNull,
      );
    });

    test('titles the trail after the shared wall', () {
      final trail = captureTrailSessionFor(
        dots: [_dot('a'), _dot('b')],
        wallTitlesByMemoryId: {
          'a': ['Courtyard'],
          'b': ['Courtyard'],
        },
      );

      expect(trail?.title, 'Courtyard trail');
      expect(trail?.memoryIds, ['a', 'b']);
      expect(trail?.source, ARTrailSource.camera);
    });

    test('falls back to a perimeter title without walls', () {
      final trail = captureTrailSessionFor(
        dots: [_dot('a')],
        wallTitlesByMemoryId: const {},
      );

      expect(trail?.title, 'Capture perimeter trail');
      expect(trail?.memoryIds, ['a']);
    });
  });

  group('captureProjectedObjects', () {
    test('keeps every nearby memory up to the limit', () {
      expect(
        captureProjectedObjects([_memory('a'), _memory('b')], _steadySensors),
        hasLength(2),
      );
    });

    test('shows at most $maxCaptureArObjects memories', () {
      final memories = [for (var i = 0; i < 8; i++) _memory('m$i')];

      expect(
        captureProjectedObjects(memories, _steadySensors),
        hasLength(maxCaptureArObjects),
      );
    });

    test('is empty with nothing nearby', () {
      expect(captureProjectedObjects(const [], _steadySensors), isEmpty);
    });
  });

  group('capture readiness prompts', () {
    test('only a snapshot that needs calibration asks first', () {
      expect(needsCalibrationBeforeCapture(_calibrate), isTrue);
      expect(needsCalibrationBeforeCapture(_steadySensors), isFalse);
    });

    test('the prompt names the problem and says what to do', () {
      expect(
        calibrationPromptMessage(_calibrate),
        'Calibrate capture before anchoring. '
        'Move near open sky for better GPS.',
      );
    });
  });

  group('anchor presets', () {
    test('every preset has its own icon', () {
      final icons = {
        for (final preset in CaptureAnchorPreset.values)
          iconForAnchorPreset(preset),
      };

      expect(icons, hasLength(CaptureAnchorPreset.values.length));
    });

    test('the confirmation names the plan', () {
      expect(
        anchorSetMessage(CaptureAnchorPreset.tight),
        'Anchor set to Tight - 15 m.',
      );
    });
  });
}
