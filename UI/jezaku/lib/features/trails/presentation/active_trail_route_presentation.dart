import 'package:material_ui/material_ui.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/services/anchor_geo_service.dart';
import 'package:jejaku/features/home/services/viewer_location.dart';
import 'package:jejaku/features/trails/models/ar_trail_route.dart';
import 'package:jejaku/features/trails/models/ar_trail_session.dart';
import 'package:jejaku/features/trails/presentation/trail_presentation.dart';

/// Pure rules behind the active trail banner and route sheet: which stops are
/// missing, how each stop and leg is labelled, and when a trail can finish.

/// Whether every stop of [progress] has been reached.
bool canFinishTrail(ARTrailProgress progress) {
  return progress.completedStopCount >= progress.totalStops;
}

/// Whether [current] is still the run [expected] was taken from: same start
/// time and same route, and not finished.
bool isSameActiveTrail(ARTrailProgress expected, ARTrailProgress? current) {
  return current != null &&
      !current.isFinished &&
      current.startedAt == expected.startedAt &&
      current.session.hasSameRouteAs(expected.session);
}

/// The route of [progress] with each stop seen from [viewerOrigin].
///
/// Stops whose memory is not in [anchorsById] are left out.
ARTrailRoute activeTrailRouteFor(
  ARTrailProgress progress,
  Map<String, AnchorMemory> anchorsById,
  Set<String> wallLinkedMemoryIds,
  ViewerLocation viewerOrigin, {
  ARTrailRouteService routeService = const ARTrailRouteService(),
  AnchorGeoService geoService = const AnchorGeoService(),
}) {
  return routeService.routeFor(
    points: [
      for (final memoryId in progress.session.memoryIds)
        if (anchorsById[memoryId] != null)
          ARTrailRoutePoint(
            memoryId: memoryId,
            title: anchorsById[memoryId]!.title,
            latitude: anchorsById[memoryId]!.latitude,
            longitude: anchorsById[memoryId]!.longitude,
            distanceFromOriginMeters:
                viewerOrigin.distanceToMemoryMeters(anchorsById[memoryId]!),
            bearingFromOriginDegrees: geoService.bearingDegrees(
              viewerOrigin.latitude,
              viewerOrigin.longitude,
              anchorsById[memoryId]!.latitude,
              anchorsById[memoryId]!.longitude,
            ),
            isPrivate: anchorsById[memoryId]!.isPrivate,
            needsCalibrationReview:
                anchorsById[memoryId]!.needsCalibrationReview,
            isWallLinked: wallLinkedMemoryIds.contains(memoryId),
          ),
    ],
  );
}

/// The first stop of [route] that has not been reached, or null.
ARTrailRoutePoint? firstMissingRoutePoint(
  ARTrailProgress progress,
  ARTrailRoute route,
) {
  for (final point in route.points) {
    if (!progress.completedMemoryIds.contains(point.memoryId)) {
      return point;
    }
  }
  return null;
}

/// The stop to send the person back to when they stand on the last stop
/// without having reached every other one; null otherwise.
ARTrailRoutePoint? activeTrailMissingStopPoint(
  ARTrailProgress progress,
  ARTrailRoute route,
) {
  if (progress.completedStopCount >= progress.totalStops ||
      progress.currentStopIndex < progress.totalStops - 1) {
    return null;
  }
  return firstMissingRoutePoint(progress, route);
}

String? _pointSpatialLabel(ARTrailRoutePoint point) {
  final distanceMeters = point.distanceFromOriginMeters;
  if (distanceMeters == null) {
    return null;
  }
  final directionLabel = point.bearingFromOriginDegrees == null
      ? null
      : formatARTrailDirection(point.bearingFromOriginDegrees!);
  if (directionLabel == null) {
    return formatARTrailPointDistance(distanceMeters);
  }
  return '${formatARTrailPointDistance(distanceMeters)} $directionLabel';
}

/// "Missing Cafe - 120 m NE" (distance and direction only when known).
String missingRoutePointLabel(ARTrailRoutePoint point) {
  final spatialLabel = _pointSpatialLabel(point);
  if (spatialLabel == null) {
    return 'Missing ${point.title}';
  }
  return 'Missing ${point.title} - $spatialLabel';
}

/// "Next missing Cafe - 120 m NE" (distance and direction only when known).
String nextMissingStopLabel(ARTrailRoutePoint point) {
  final spatialLabel = _pointSpatialLabel(point);
  if (spatialLabel == null) {
    return 'Next missing ${point.title}';
  }
  return 'Next missing ${point.title} - $spatialLabel';
}

/// The context line of a stop: distance and direction, wall, private and
/// review flags, joined with " - ".
String stopContextLabel(ARTrailRoutePoint point) {
  final labels = <String>[];
  final spatialLabel = _pointSpatialLabel(point);
  if (spatialLabel != null) {
    labels.add(spatialLabel);
  }
  if (point.isWallLinked) {
    labels.add('Wall stop');
  }
  if (point.isPrivate) {
    labels.add('Private');
  }
  if (point.needsCalibrationReview) {
    labels.add('Needs review');
  }

  return labels.isEmpty ? 'Route stop' : labels.join(' - ');
}

/// How much of the trail is left. On the last stop with stops still missing
/// it counts stops rather than walking effort.
String trailProgressRemainingLabel(
  ARTrailProgress progress,
  ARTrailRoute route,
) {
  if (progress.completedStopCount < progress.totalStops &&
      progress.currentStopIndex >= progress.totalStops - 1) {
    return remainingStopCountLabel(progress, whenComplete: 'Route complete');
  }
  return route.remainingEffortLabelFrom(progress.currentMemoryId);
}

/// "Current <title>" for the stop the person is on.
String currentStopLabel(ARTrailProgress progress, ARTrailRoute route) {
  for (final point in route.points) {
    if (point.memoryId == progress.currentMemoryId) {
      return 'Current ${point.title}';
    }
  }
  return 'Current ${progress.currentMemoryId}';
}

/// "2 stops left before this trail can be finished."
String activeTrailNotReadyMessage(ARTrailProgress progress) {
  final remainingStopCount = progress.totalStops - progress.completedStopCount;
  final stopLabel = remainingStopCount == 1 ? 'stop' : 'stops';
  return '$remainingStopCount $stopLabel left before this trail can be '
      'finished.';
}

/// Where one stop of the route stands for the person walking it.
enum ActiveTrailStopStatus {
  completed,
  current,
  missing,
  upcoming;

  String get label {
    return switch (this) {
      ActiveTrailStopStatus.completed => 'Completed',
      ActiveTrailStopStatus.current => 'Current stop',
      ActiveTrailStopStatus.missing => 'Missing stop',
      ActiveTrailStopStatus.upcoming => 'Upcoming',
    };
  }

  String get actionLabel {
    return switch (this) {
      ActiveTrailStopStatus.completed => 'Completed - jump back',
      ActiveTrailStopStatus.current => 'Current stop - resume here',
      ActiveTrailStopStatus.missing => 'Missing before finish - go back',
      ActiveTrailStopStatus.upcoming => 'Upcoming - jump ahead',
    };
  }

  IconData? get icon {
    return switch (this) {
      ActiveTrailStopStatus.completed => Icons.check_circle_outline,
      ActiveTrailStopStatus.current => Icons.my_location,
      ActiveTrailStopStatus.missing => Icons.pending_actions_outlined,
      ActiveTrailStopStatus.upcoming => null,
    };
  }
}

/// Where one leg of the route stands for the person walking it.
enum ActiveTrailLegStatus {
  completed,
  current,
  gap,
  upcoming;

  String get label {
    return switch (this) {
      ActiveTrailLegStatus.completed => 'Completed leg',
      ActiveTrailLegStatus.current => 'Current leg',
      ActiveTrailLegStatus.gap => 'Missing stop gap',
      ActiveTrailLegStatus.upcoming => 'Upcoming leg',
    };
  }
}

/// The status of [point], the stop at [stopIndex] of the route.
ActiveTrailStopStatus activeTrailStopStatusFor(
  ARTrailRoutePoint point,
  int stopIndex,
  ARTrailProgress progress,
) {
  if (point.memoryId == progress.currentMemoryId) {
    return ActiveTrailStopStatus.current;
  }
  if (progress.completedMemoryIds.contains(point.memoryId)) {
    return ActiveTrailStopStatus.completed;
  }
  if (stopIndex < progress.currentStopIndex) {
    return ActiveTrailStopStatus.missing;
  }
  return ActiveTrailStopStatus.upcoming;
}

/// The status of [leg].
ActiveTrailLegStatus activeTrailLegStatusFor(
  ARTrailRouteLeg leg,
  ARTrailProgress progress,
) {
  final fromReached = progress.completedMemoryIds.contains(leg.from.memoryId);
  final toReached = progress.completedMemoryIds.contains(leg.to.memoryId);

  if (leg.from.memoryId == progress.currentMemoryId) {
    return ActiveTrailLegStatus.current;
  }
  if (!fromReached && toReached) {
    return ActiveTrailLegStatus.gap;
  }
  if (fromReached && toReached) {
    return ActiveTrailLegStatus.completed;
  }
  return ActiveTrailLegStatus.upcoming;
}
