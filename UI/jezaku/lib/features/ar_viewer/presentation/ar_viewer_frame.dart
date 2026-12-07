import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jejaku/features/ar_viewer/models/ar_memory_projection.dart';
import 'package:jejaku/features/ar_viewer/models/ar_memory_scene_diagnostics.dart';
import 'package:jejaku/features/ar_viewer/states/ar_capture_provider.dart';
import 'package:jejaku/features/home/models/anchor_journey_step.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/trails/models/ar_trail_session.dart';
import 'package:jejaku/features/virtual_wall/models/ar_wall.dart';
import 'package:jezaku_ar/jezaku_ar.dart';

/// Everything one build of the viewer derives from providers and state: the
/// projected, visible and active anchors, the focused anchor with its walls and
/// journey step, and the AR capability/capture snapshots the panels render.
///
/// Computed once per build by `_deriveFrame` in the viewer screen so the
/// widget tree below only reads it.
class ARViewerFrame {
  const ARViewerFrame({
    required this.anchors,
    required this.viewerOrigin,
    required this.arCapabilities,
    required this.arSessionPlan,
    required this.arCapture,
    required this.sceneDiagnostics,
    required this.trailProgress,
    required this.trailStopNumbers,
    required this.viewable,
    required this.activeProjectedAnchors,
    required this.focusedAnchor,
    required this.linkedWalls,
    required this.journeyStep,
    required this.wallTitlesByMemoryId,
    required this.sourceWall,
    required this.extraWalls,
  });

  final List<AnchorMemory> anchors;
  final JejakuGeoOrigin viewerOrigin;
  final AsyncValue<JejakuARCapabilities> arCapabilities;
  final AsyncValue<JejakuARSessionPlan> arSessionPlan;
  final ARViewerCaptureState arCapture;
  final ARMemorySceneDiagnostics sceneDiagnostics;
  final ARTrailProgress? trailProgress;
  final Map<String, int> trailStopNumbers;
  final List<ARMemoryProjection> viewable;
  final List<ARMemoryProjection> activeProjectedAnchors;
  final ARMemoryProjection? focusedAnchor;
  final List<ARWall> linkedWalls;
  final AnchorJourneyStep? journeyStep;
  final Map<String, List<String>> wallTitlesByMemoryId;
  final ARWall? sourceWall;
  final List<ARWall> extraWalls;
}

/// Titles of the walls each memory is linked to, in the order the walls are
/// given, so a frame can say which walls it hangs on.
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
