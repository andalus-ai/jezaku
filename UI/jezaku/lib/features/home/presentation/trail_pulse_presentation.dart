import 'package:jejaku/features/trails/models/ar_trail_session.dart';
import 'package:jejaku/features/trails/presentation/trail_presentation.dart';
import 'package:material_ui/material_ui.dart';

/// A quick action shown on the trail pulse card.
class TrailPulseAction {
  const TrailPulseAction({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
}

bool hasTrailPulse({
  required ARTrailHistorySummary trailSummary,
  required List<SavedARTrail> savedTrails,
  required List<ARTrailAchievementUnlock> recentUnlocks,
}) {
  return trailSummary.hasHistory ||
      savedTrails.isNotEmpty ||
      recentUnlocks.isNotEmpty;
}

TrailPulseAction? trailPulseGoalAction({
  required List<ARTrailAchievement> achievements,
  required ARTrailLifetimeStats lifetimeStats,
  required VoidCallback? onStartNearbyTrail,
  required ValueChanged<String> onOpenRoute,
  required VoidCallback? onOpenProfile,
}) {
  final nextAchievement = nextTrailAchievement(achievements);
  if (nextAchievement == null) {
    return null;
  }

  switch (nextAchievement.id) {
    case ARTrailAchievementId.firstTrail:
    case ARTrailAchievementId.stopCollector:
      final startNearbyTrail = onStartNearbyTrail;
      if (startNearbyTrail == null) {
        return null;
      }
      return TrailPulseAction(
        icon: Icons.near_me_outlined,
        tooltip: 'Start nearby AR trail for ${nextAchievement.title}',
        onPressed: startNearbyTrail,
      );
    case ARTrailAchievementId.cameraExplorer:
      return _routeTrailPulseAction(
        source: ARTrailSource.camera,
        tooltip: 'Open camera for ${nextAchievement.title}',
        onOpenRoute: onOpenRoute,
      );
    case ARTrailAchievementId.wallExplorer:
      return _routeTrailPulseAction(
        source: ARTrailSource.virtualWall,
        tooltip: 'Open virtual walls for ${nextAchievement.title}',
        onOpenRoute: onOpenRoute,
      );
    case ARTrailAchievementId.sourceSampler:
      final suggestedSources = lifetimeStats.suggestedSources();
      final source = suggestedSources.isEmpty
          ? ARTrailSource.nearby
          : suggestedSources.first;
      if (source == ARTrailSource.nearby && onStartNearbyTrail != null) {
        return TrailPulseAction(
          icon: trailSourceIcon(source),
          tooltip: 'Start nearby AR trail for ${nextAchievement.title}',
          onPressed: onStartNearbyTrail,
        );
      }
      return _routeTrailPulseAction(
        source: source,
        tooltip: 'Try ${source.label} for ${nextAchievement.title}',
        onOpenRoute: onOpenRoute,
      );
    case ARTrailAchievementId.routeKeeper:
      final openProfile = onOpenProfile;
      if (openProfile == null) {
        return null;
      }
      return TrailPulseAction(
        icon: Icons.route_outlined,
        tooltip: 'Open trail library for ${nextAchievement.title}',
        onPressed: openProfile,
      );
  }
}

TrailPulseAction _routeTrailPulseAction({
  required ARTrailSource source,
  required String tooltip,
  required ValueChanged<String> onOpenRoute,
}) {
  return TrailPulseAction(
    icon: trailSourceIcon(source),
    tooltip: tooltip,
    onPressed: () => onOpenRoute(routeForTrailSource(source)),
  );
}

String trailPulseStatsLabel({
  required ARTrailHistorySummary summary,
  required List<SavedARTrail> savedTrails,
}) {
  final savedTrailLabel =
      savedTrails.length == 1 ? 'saved trail' : 'saved trails';
  if (summary.hasHistory) {
    return '${summary.completedTrailLabel} - '
        '${summary.reachedStopLabel} - '
        '${savedTrails.length} $savedTrailLabel';
  }

  return '${savedTrails.length} $savedTrailLabel';
}

String trailPulseGoalLabel({
  required ARTrailAchievement? nextAchievement,
  required ARTrailAchievementUnlock? latestUnlock,
}) {
  if (nextAchievement != null) {
    return 'Next ${nextAchievement.title} - ${nextAchievement.progressLabel}';
  }

  if (latestUnlock != null) {
    return 'Latest ${latestUnlock.title} unlocked';
  }

  return 'All trail goals complete';
}
