import 'package:intl/intl.dart';
import 'package:jejaku/features/home/presentation/anchor_journey_text.dart';
import 'package:jejaku/features/trails/models/ar_trail_route.dart';
import 'package:jejaku/features/trails/models/ar_trail_session.dart';
import 'package:jejaku/features/trails/presentation/trail_progress_text.dart';
import 'package:jejaku/l10n/l10n.dart';

/// Route wording in the language the app is showing. Each function mirrors an
/// English formatter in `ar_trail_route.dart` or
/// `active_trail_route_presentation.dart`, which stay for diagnostics.
/// Compass letters (N, NE, ...) are shared by both languages for now.

/// Mirrors `formatARTrailRouteDistance`.
String trailRouteDistanceText(AppLocalizations l10n, double distanceMeters) {
  return journeyDistanceText(l10n, distanceMeters);
}

/// Mirrors `formatARTrailPointDistance`: whole metres stay whole, anything
/// else gets one decimal.
String trailPointDistanceText(AppLocalizations l10n, double distanceMeters) {
  if (distanceMeters == distanceMeters.roundToDouble()) {
    return l10n.journeyDistanceMeters(distanceMeters.round());
  }
  final separator =
      NumberFormat.decimalPattern(l10n.localeName).symbols.DECIMAL_SEP;
  return l10n.trailDistanceMetersDecimal(
    distanceMeters.toStringAsFixed(1).replaceFirst('.', separator),
  );
}

/// Mirrors `formatARTrailWalkTime`.
String trailWalkTimeText(AppLocalizations l10n, double distanceMeters) {
  if (distanceMeters < 80) {
    return l10n.trailWalkUnderMinute;
  }
  return l10n.trailWalkMinutes((distanceMeters / 80).ceil());
}

/// Mirrors `ARTrailRoute.remainingEffortLabelFrom`.
String trailRemainingEffortText(
  AppLocalizations l10n,
  ARTrailRoute route,
  String memoryId,
) {
  final remaining = route.remainingDistanceMetersFrom(memoryId);
  if (remaining <= 0) {
    return l10n.trailRouteComplete;
  }
  return l10n.trailRemainingEffort(
    trailRouteDistanceText(l10n, remaining),
    trailWalkTimeText(l10n, remaining),
  );
}

/// Mirrors `trailProgressRemainingLabel`.
String trailProgressRemainingText(
  AppLocalizations l10n,
  ARTrailProgress progress,
  ARTrailRoute route,
) {
  if (progress.completedStopCount < progress.totalStops &&
      progress.currentStopIndex >= progress.totalStops - 1) {
    return progress.stopsLeftText(
      l10n,
      whenComplete: l10n.trailRouteComplete,
    );
  }
  return trailRemainingEffortText(l10n, route, progress.currentMemoryId);
}

/// Mirrors `missingRoutePointLabel`.
String missingRoutePointText(AppLocalizations l10n, ARTrailRoutePoint point) {
  final distanceMeters = point.distanceFromOriginMeters;
  if (distanceMeters == null) {
    return l10n.trailMissingStop(point.title);
  }
  final bearing = point.bearingFromOriginDegrees;
  final distance = trailPointDistanceText(l10n, distanceMeters);
  final where =
      bearing == null ? distance : '$distance ${formatARTrailDirection(bearing)}';
  return l10n.trailMissingStopAt(point.title, where);
}
