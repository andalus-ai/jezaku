import 'package:material_ui/material_ui.dart';
import 'package:jejaku/features/ar_viewer/models/ar_memory_projection.dart';
import 'package:jejaku/features/camera/models/capture_minimap_dot.dart';
import 'package:jejaku/features/camera/models/capture_sensor_snapshot.dart';
import 'package:jejaku/features/camera/states/capture_session_provider.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/trails/models/ar_trail_route.dart';
import 'package:jejaku/features/trails/models/ar_trail_session.dart';
import 'package:jejaku/features/virtual_wall/models/ar_wall.dart';
import 'package:jezaku_ar/jezaku_ar.dart';

/// Which assists the camera shows over the preview: the navigation "cockpit"
/// (telemetry and minimap) and, inside it, the grid and the level indicator.
class CameraCockpitState {
  const CameraCockpitState({
    this.isVisible = false,
    this.isGridVisible = false,
    this.isLevelVisible = false,
  });

  final bool isVisible;
  final bool isGridVisible;
  final bool isLevelVisible;

  CameraCockpitState copyWith({
    bool? isVisible,
    bool? isGridVisible,
    bool? isLevelVisible,
  }) {
    return CameraCockpitState(
      isVisible: isVisible ?? this.isVisible,
      isGridVisible: isGridVisible ?? this.isGridVisible,
      isLevelVisible: isLevelVisible ?? this.isLevelVisible,
    );
  }

  /// The state after the cockpit button is pressed. Opening the cockpit with
  /// no assist chosen turns the level on, so it never opens empty.
  CameraCockpitState toggled() {
    final opening = !isVisible;
    return copyWith(
      isVisible: opening,
      isLevelVisible:
          opening && !isGridVisible && !isLevelVisible ? true : isLevelVisible,
    );
  }
}

/// How many nearby memories are previewed as AR cards over the camera.
const maxCaptureArObjects = 5;

/// The nearest memories as seen from the capture snapshot, limited to
/// [maxCaptureArObjects]. Memories out of range are kept: the camera previews
/// what is around, not only what is placeable.
List<ARMemoryProjection> captureProjectedObjects(
  List<AnchorMemory> anchors,
  CaptureSensorSnapshot snapshot,
) {
  final projected = projectAnchorMemories(
    memories: anchors,
    viewerPose: JejakuViewerPose(
      origin: JejakuGeoOrigin(
        latitude: snapshot.latitude,
        longitude: snapshot.longitude,
        altitudeMeters: snapshot.altitudeMeters,
        altitudeAccuracyMeters: snapshot.altitudeAccuracyMeters,
      ),
      headingDegrees: snapshot.headingDegrees,
      pitchDegrees: snapshot.pitchDegrees,
      horizontalFovDegrees: 118,
      verticalFovDegrees: 56,
      maxDistanceMeters: 100,
    ),
    onlyInRange: false,
  );
  return projected.take(maxCaptureArObjects).toList(growable: false);
}

/// The titles of the virtual walls each memory is linked to, in wall order.
Map<String, List<String>> wallTitlesByMemoryId(Iterable<ARWall> walls) {
  final titlesByMemoryId = <String, List<String>>{};
  for (final wall in walls) {
    for (final memoryId in wall.linkedMemoryIds) {
      titlesByMemoryId.update(
        memoryId,
        (titles) => [...titles, wall.title],
        ifAbsent: () => [wall.title],
      );
    }
  }
  return titlesByMemoryId;
}

/// A name for a route through [dots] taken from the walls they hang on: the
/// wall covering most stops, plus a count of the others
/// ("Courtyard + 2 walls"). Null for fewer than two stops or no walls.
String? wallRouteLabelFor({
  required List<CaptureMinimapDot> dots,
  required Map<String, List<String>> wallTitlesByMemoryId,
}) {
  if (dots.length < 2) {
    return null;
  }

  final wallStopCounts = <String, int>{};
  for (final dot in dots) {
    final titles = wallTitlesByMemoryId[dot.memoryId] ?? const <String>[];
    for (final title in titles.toSet()) {
      wallStopCounts.update(title, (count) => count + 1, ifAbsent: () => 1);
    }
  }

  if (wallStopCounts.isEmpty) {
    return null;
  }

  final wallsByCoverage = wallStopCounts.entries.toList()
    ..sort((a, b) {
      final countComparison = b.value.compareTo(a.value);
      if (countComparison != 0) {
        return countComparison;
      }
      return a.key.compareTo(b.key);
    });
  final primaryWall = wallsByCoverage.first.key;
  final extraWallCount = wallsByCoverage.length - 1;
  if (extraWallCount == 0) {
    return primaryWall;
  }

  return '$primaryWall + $extraWallCount '
      'wall${extraWallCount == 1 ? '' : 's'}';
}

/// The trail the minimap offers to walk through [dots], titled after their
/// wall when they share one. Null when there is nothing to walk.
ARTrailSession? captureTrailSessionFor({
  required List<CaptureMinimapDot> dots,
  required Map<String, List<String>> wallTitlesByMemoryId,
}) {
  if (dots.isEmpty) {
    return null;
  }
  final wallRouteLabel = wallRouteLabelFor(
    dots: dots,
    wallTitlesByMemoryId: wallTitlesByMemoryId,
  );
  return ARTrailSession.fromMemoryIds(
    title: wallRouteLabel == null
        ? 'Capture perimeter trail'
        : '$wallRouteLabel trail',
    memoryIds: [for (final dot in dots) dot.memoryId],
    source: ARTrailSource.camera,
  );
}

/// Whether the sensors are too uncertain to anchor a memory without asking.
bool needsCalibrationBeforeCapture(CaptureSensorSnapshot snapshot) {
  return snapshot.captureReadinessLevel == CaptureReadinessLevel.calibrate;
}

String calibrationPromptMessage(CaptureSensorSnapshot snapshot) {
  return '${snapshot.captureReadinessLabel} before anchoring. '
      '${snapshot.captureGuidanceLabel}';
}

const captureFailedMessage =
    'Could not prepare this capture. Your camera is still ready.';

String anchorSetMessage(CaptureAnchorPreset preset) {
  return 'Anchor set to ${preset.planLabel}.';
}

IconData iconForAnchorPreset(CaptureAnchorPreset preset) {
  return switch (preset) {
    CaptureAnchorPreset.tight => Icons.center_focus_strong,
    CaptureAnchorPreset.standard => Icons.radar,
    CaptureAnchorPreset.area => Icons.crop_free,
    CaptureAnchorPreset.perimeter => Icons.explore_outlined,
  };
}

/// The route points the trail service measures for [dots], in order.
List<ARTrailRoutePoint> trailRoutePointsForDots(
  List<CaptureMinimapDot> dots,
) {
  return [
    for (final dot in dots)
      ARTrailRoutePoint(
        memoryId: dot.memoryId,
        title: dot.title,
        latitude: dot.latitude,
        longitude: dot.longitude,
        distanceFromOriginMeters: dot.distanceMeters,
        bearingFromOriginDegrees: dot.bearingDegrees,
        isPrivate: dot.isPrivate,
        needsCalibrationReview: dot.needsCalibrationReview,
      ),
  ];
}
