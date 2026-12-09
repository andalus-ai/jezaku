import 'package:jejaku/features/ar_viewer/models/ar_memory_projection.dart';
import 'package:jejaku/features/home/models/anchor_journey_step.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/trails/models/ar_trail_session.dart';
import 'package:jejaku/features/virtual_wall/models/ar_wall.dart';

/// The walls a route runs through: [routeWalls] link at least one stop,
/// [sourceWall] is where the route started (if known) and [extraWalls] are the
/// other route walls.
class ARRouteWalls {
  const ARRouteWalls({
    this.routeWalls = const [],
    this.sourceWall,
    this.extraWalls = const [],
  });

  final List<ARWall> routeWalls;
  final ARWall? sourceWall;
  final List<ARWall> extraWalls;
}

/// Picks things out of the viewer's lists for a route or trail: which walls
/// carry the route, which wall a trail started from, which stop is still
/// missing, which projection is focused. Pure, so the screen only wires it.
class ARRoutePlanner {
  const ARRoutePlanner();

  /// The projection for [memoryId], or null.
  ARMemoryProjection? focusedAnchor(
    List<ARMemoryProjection> anchors,
    String? memoryId,
  ) {
    if (memoryId == null) {
      return null;
    }
    for (final anchor in anchors) {
      if (anchor.memory.id == memoryId) {
        return anchor;
      }
    }
    return null;
  }

  /// The first stop of [progress]'s trail that is not completed yet and is
  /// among [anchors]; null when finished, unknown or not loaded.
  ARMemoryProjection? firstMissingTrailAnchor(
    ARTrailProgress? progress,
    List<ARMemoryProjection> anchors,
  ) {
    if (progress == null) {
      return null;
    }
    final anchorsById = <String, ARMemoryProjection>{
      for (final anchor in anchors) anchor.memory.id: anchor,
    };
    for (final memoryId in progress.session.memoryIds) {
      if (!progress.completedMemoryIds.contains(memoryId)) {
        return anchorsById[memoryId];
      }
    }
    return null;
  }

  /// Walls that link at least one route stop, the most covered first, ties by
  /// title.
  List<ARWall> routeWalls(List<ARWall> walls, Iterable<String> routeMemoryIds) {
    final routeIds = routeMemoryIds.toSet();
    if (routeIds.isEmpty) {
      return const [];
    }
    final covered = [
      for (final wall in walls)
        (
          wall: wall,
          stopCount:
              wall.linkedMemoryIds.where((id) => routeIds.contains(id)).length,
        ),
    ].where((entry) => entry.stopCount > 0).toList()
      ..sort((a, b) {
        final byStops = b.stopCount.compareTo(a.stopCount);
        return byStops != 0 ? byStops : a.wall.title.compareTo(b.wall.title);
      });
    return [for (final entry in covered) entry.wall];
  }

  /// The wall the route started from: the one named by [sourceWallId], or for
  /// a camera-started trail the best route wall. Null when the named wall is
  /// not among [walls].
  ARWall? sourceWall(
    List<ARWall> walls, {
    required String? sourceWallId,
    required ARTrailSession? trailSession,
    required List<ARWall> routeWalls,
  }) {
    if (sourceWallId != null) {
      for (final wall in walls) {
        if (wall.id == sourceWallId) {
          return wall;
        }
      }
      return null;
    }
    if (trailSession == null || trailSession.source != ARTrailSource.camera) {
      return null;
    }
    return routeWalls.isEmpty ? null : routeWalls.first;
  }

  /// One-based stop number per memory id, in route order. When an id repeats,
  /// the later position wins. Empty for no route.
  Map<String, int> trailStopNumbers(List<String> memoryIds) {
    return {
      for (var index = 0; index < memoryIds.length; index++)
        memoryIds[index]: index + 1,
    };
  }

  /// Route walls, source wall and the remaining route walls in one pass.
  ARRouteWalls resolveWalls(
    List<ARWall> walls, {
    required List<String> routeMemoryIds,
    required String? sourceWallId,
    required ARTrailSession? trailSession,
  }) {
    final routeWalls = this.routeWalls(walls, routeMemoryIds);
    final source = sourceWall(
      walls,
      sourceWallId: sourceWallId,
      trailSession: trailSession,
      routeWalls: routeWalls,
    );
    return ARRouteWalls(
      routeWalls: routeWalls,
      sourceWall: source,
      extraWalls: source == null
          ? const []
          : [
              for (final wall in routeWalls)
                if (wall.id != source.id) wall,
            ],
    );
  }

  /// The memories named by [memoryIds], in route order; unknown ids are
  /// skipped.
  List<AnchorMemory> journeyAnchors(
    List<AnchorMemory> anchors,
    List<String> memoryIds,
  ) {
    final anchorsById = <String, AnchorMemory>{
      for (final anchor in anchors) anchor.id: anchor,
    };
    return [
      for (final memoryId in memoryIds)
        if (anchorsById[memoryId] != null) anchorsById[memoryId]!,
    ];
  }

  /// The step for [memoryId], or null.
  AnchorJourneyStep? journeyStepFor(
    List<AnchorJourneyStep> steps,
    String memoryId,
  ) {
    for (final step in steps) {
      if (step.memory.id == memoryId) {
        return step;
      }
    }
    return null;
  }

  /// How many free-roaming (non-trail) anchors the viewer works with at once.
  static const int maxFreeAnchors = 8;

  /// The anchors the viewer actively shows, from the viewable [anchors].
  ///
  /// Without a trail (empty [trailStopNumbers]) this is the first
  /// [maxFreeAnchors], plus the focused anchor when it would otherwise be cut
  /// so a recenter target is never lost. On a trail it is the trail's stops in
  /// route order, skipping any that are not viewable, however many there are.
  List<ARMemoryProjection> activeAnchors(
    List<ARMemoryProjection> anchors, {
    required Map<String, int> trailStopNumbers,
    required List<String> routeMemoryIds,
    required String? focusedMemoryId,
  }) {
    if (trailStopNumbers.isEmpty) {
      final active = anchors.take(maxFreeAnchors).toList(growable: true);
      if (focusedMemoryId != null &&
          !active.any((anchor) => anchor.memory.id == focusedMemoryId)) {
        for (final anchor in anchors) {
          if (anchor.memory.id == focusedMemoryId) {
            active.add(anchor);
            break;
          }
        }
      }
      return active;
    }

    return inRouteOrder(anchors, routeMemoryIds);
  }

  /// The route's stops among [anchors], in route order; stops that are not
  /// viewable are skipped.
  List<ARMemoryProjection> inRouteOrder(
    List<ARMemoryProjection> anchors,
    List<String> routeMemoryIds,
  ) {
    final anchorsById = <String, ARMemoryProjection>{
      for (final anchor in anchors) anchor.memory.id: anchor,
    };
    return [
      for (final memoryId in routeMemoryIds)
        if (anchorsById[memoryId] != null) anchorsById[memoryId]!,
    ];
  }

  /// What the anchor list sheet shows: all [anchors] when there is no route,
  /// otherwise just the route's stops in route order.
  List<ARMemoryProjection> sheetAnchors(
    List<ARMemoryProjection> anchors,
    List<String> routeMemoryIds,
  ) {
    return routeMemoryIds.isEmpty
        ? anchors
        : inRouteOrder(anchors, routeMemoryIds);
  }

  /// Where the Recenter button points: the focused anchor if it is among
  /// [anchors], otherwise the first one; null when there is nothing to show.
  ARMemoryProjection? recenterTarget(
    List<ARMemoryProjection> anchors,
    String? focusedMemoryId,
  ) {
    return focusedAnchor(anchors, focusedMemoryId) ??
        (anchors.isEmpty ? null : anchors.first);
  }
}
