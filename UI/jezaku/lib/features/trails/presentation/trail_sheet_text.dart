import 'package:jejaku/features/trails/models/ar_trail_route.dart';
import 'package:jejaku/features/trails/models/ar_trail_session.dart';
import 'package:jejaku/features/trails/presentation/active_trail_route_presentation.dart';
import 'package:jejaku/features/trails/presentation/trail_route_text.dart';
import 'package:jejaku/l10n/l10n.dart';

/// Wording of the active trail route sheet in the language the app is
/// showing. Each function mirrors an English label on the route model or in
/// `active_trail_route_presentation.dart`, which stay for diagnostics. Compass
/// letters are shared by both languages for now.

String _spatialText(AppLocalizations l10n, ARTrailRoutePoint point) {
  final distanceMeters = point.distanceFromOriginMeters;
  if (distanceMeters == null) {
    return '';
  }
  final distance = trailPointDistanceText(l10n, distanceMeters);
  final bearing = point.bearingFromOriginDegrees;
  return bearing == null
      ? distance
      : '$distance ${formatARTrailDirection(bearing)}';
}

extension ARTrailRouteText on ARTrailRoute {
  /// Mirrors `routeEffortLabel`: "1.2 km - 16 min walk".
  String effortText(AppLocalizations l10n) {
    return '${trailRouteDistanceText(l10n, routeDistanceMeters)} - '
        '${trailWalkTimeText(l10n, routeDistanceMeters)}';
  }

  /// Mirrors `routeHeadingLabel`: "Route N to NE".
  String headingText(AppLocalizations l10n) {
    final firstBearing = firstPoint?.bearingFromOriginDegrees ??
        (legs.isEmpty ? null : legs.first.bearingDegrees);
    final farthestBearing = farthestPoint?.bearingFromOriginDegrees ??
        (legs.isEmpty ? firstBearing : legs.last.bearingDegrees);
    return l10n.trailRouteHeading(
      formatARTrailDirection(firstBearing ?? 0),
      formatARTrailDirection(farthestBearing ?? 0),
    );
  }

  /// Mirrors `routeContextLabel`.
  String contextText(AppLocalizations l10n) {
    if (wallLinkedStopCount <= 0) {
      return headingText(l10n);
    }
    return '${headingText(l10n)} - ${l10n.trailWallStops(wallLinkedStopCount)}';
  }

  /// Mirrors `advisoryLabel`.
  String advisoryText(AppLocalizations l10n) {
    if (privateStopCount > 0 && reviewStopCount > 0) {
      return '${l10n.trailPrivateStops(privateStopCount)} - '
          '${l10n.trailReviewStops(reviewStopCount)}';
    }
    if (privateStopCount > 0) {
      return l10n.trailPrivateStops(privateStopCount);
    }
    if (reviewStopCount > 0) {
      return l10n.trailReviewStops(reviewStopCount);
    }
    return l10n.trailPublicRoute;
  }
}

extension ARTrailRouteLegText on ARTrailRouteLeg {
  String _where(AppLocalizations l10n) {
    return '${trailRouteDistanceText(l10n, distanceMeters)} $directionLabel';
  }

  /// Mirrors `nextStopLabel`: "Next Cafe - 40 m E".
  String nextStopText(AppLocalizations l10n) {
    return l10n.trailNextStop(to.title, _where(l10n));
  }

  /// "To Cafe - 40 m E", as on the leg tile.
  String toStopText(AppLocalizations l10n) {
    return l10n.trailLegTo(to.title, _where(l10n));
  }
}

extension ActiveTrailStopStatusText on ActiveTrailStopStatus {
  /// Mirrors `actionLabel`.
  String actionText(AppLocalizations l10n) {
    return switch (this) {
      ActiveTrailStopStatus.completed => l10n.trailStopActionCompleted,
      ActiveTrailStopStatus.current => l10n.trailStopActionCurrent,
      ActiveTrailStopStatus.missing => l10n.trailStopActionMissing,
      ActiveTrailStopStatus.upcoming => l10n.trailStopActionUpcoming,
    };
  }
}

extension ActiveTrailLegStatusText on ActiveTrailLegStatus {
  /// Mirrors `label`.
  String labelText(AppLocalizations l10n) {
    return switch (this) {
      ActiveTrailLegStatus.completed => l10n.trailLegCompleted,
      ActiveTrailLegStatus.current => l10n.trailLegCurrent,
      ActiveTrailLegStatus.gap => l10n.trailLegGap,
      ActiveTrailLegStatus.upcoming => l10n.trailLegUpcoming,
    };
  }
}

/// Mirrors `currentStopLabel`.
String currentStopText(
  AppLocalizations l10n,
  ARTrailProgress progress,
  ARTrailRoute route,
) {
  for (final point in route.points) {
    if (point.memoryId == progress.currentMemoryId) {
      return l10n.trailCurrentStop(point.title);
    }
  }
  return l10n.trailCurrentStop(progress.currentMemoryId);
}

/// Mirrors `stopContextLabel`.
String stopContextText(AppLocalizations l10n, ARTrailRoutePoint point) {
  final labels = <String>[];
  final spatial = _spatialText(l10n, point);
  if (spatial.isNotEmpty) {
    labels.add(spatial);
  }
  if (point.isWallLinked) {
    labels.add(l10n.trailStopWall);
  }
  if (point.isPrivate) {
    labels.add(l10n.trailStopPrivate);
  }
  if (point.needsCalibrationReview) {
    labels.add(l10n.trailStopNeedsReview);
  }
  return labels.isEmpty ? l10n.trailStopDefault : labels.join(' - ');
}

/// Mirrors `nextMissingStopLabel`.
String nextMissingStopText(AppLocalizations l10n, ARTrailRoutePoint point) {
  final spatial = _spatialText(l10n, point);
  if (spatial.isEmpty) {
    return l10n.trailNextMissing(point.title);
  }
  return l10n.trailNextMissingAt(point.title, spatial);
}
