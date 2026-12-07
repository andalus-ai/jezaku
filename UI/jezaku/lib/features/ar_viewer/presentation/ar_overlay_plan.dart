import 'package:jejaku/features/ar_viewer/models/ar_memory_projection.dart';
import 'package:jejaku/features/ar_viewer/services/ar_overlay_anchor_selector.dart';
import 'package:jejaku/features/ar_viewer/services/ar_overlay_layout.dart';
import 'package:material_ui/material_ui.dart' show Alignment;

/// Which frames get a 2D fallback card over the camera, and where.
///
/// Frames the native scene already placed are drawn by the AR renderer at
/// their real pose, so they get no card. The focused frame comes first, then
/// the nearest visible ones, capped at a few so the screen stays readable; the
/// radar and list still expose the whole collection. Cards are then spread so
/// they do not sit on top of one another.
class AROverlayPlan {
  const AROverlayPlan({
    required this.placements,
    required this.candidateCount,
    required this.visibleCount,
  });

  factory AROverlayPlan.of(
    List<ARMemoryProjection> anchors, {
    required String? focusedMemoryId,
    required Set<String> nativelyPlacedIds,
  }) {
    final ordered = AROverlayAnchorSelector.select<ARMemoryProjection>(
      anchors,
      idOf: (anchor) => anchor.memory.id,
      distanceMetersOf: (anchor) => anchor.projection.distanceMeters,
      isVisibleOf: (anchor) => anchor.projection.isVisible,
      focusedId: focusedMemoryId,
      nativelyPlacedIds: nativelyPlacedIds,
    );
    final placements = AROverlayLayout.place<ARMemoryProjection>(
      ordered,
      idOf: (anchor) => anchor.memory.id,
      projectedAlignmentOf: (anchor) =>
          Alignment(anchor.projection.alignmentX, anchor.projection.alignmentY),
      focusedId: focusedMemoryId,
    );
    return AROverlayPlan(
      placements: placements,
      candidateCount: anchors.length,
      visibleCount:
          anchors.where((anchor) => anchor.projection.isVisible).length,
    );
  }

  /// Cards to draw, in draw order (focused first).
  final List<AROverlayPlacement<ARMemoryProjection>> placements;

  /// Anchors considered, before any filtering.
  final int candidateCount;

  /// Anchors whose projection is on screen.
  final int visibleCount;

  /// Number of cards that will be drawn.
  int get renderedCount => placements.length;
}
