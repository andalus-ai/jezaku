import 'package:jejaku/features/home/presentation/trail_pulse_presentation.dart';
import 'package:jejaku/features/trails/models/ar_trail_session.dart';
import 'package:jejaku/features/trails/presentation/trail_presentation.dart';
import 'package:jezaku_ds/jezaku_ds.dart'
    show JzRadius, JzSpacing, JzTypography;
import 'package:material_ui/material_ui.dart';

class TrailPulseCard extends StatelessWidget {
  const TrailPulseCard({
    super.key,
    required this.summary,
    required this.savedTrails,
    required this.achievements,
    required this.lifetimeStats,
    required this.recentUnlocks,
    required this.onOpenProfile,
    required this.onReplayTrail,
    required this.onStartNearbyTrail,
    required this.onOpenRoute,
  });

  final ARTrailHistorySummary summary;
  final List<SavedARTrail> savedTrails;
  final List<ARTrailAchievement> achievements;
  final ARTrailLifetimeStats lifetimeStats;
  final List<ARTrailAchievementUnlock> recentUnlocks;
  final VoidCallback? onOpenProfile;
  final ValueChanged<ARTrailSession>? onReplayTrail;
  final VoidCallback? onStartNearbyTrail;
  final ValueChanged<String> onOpenRoute;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final latestUnlock = recentUnlocks.isEmpty ? null : recentUnlocks.first;
    final latestSavedTrail = savedTrails.isEmpty ? null : savedTrails.first;
    final replaySession =
        latestSavedTrail?.session ?? summary.latestTrail?.session;
    final replayTooltip = latestSavedTrail == null
        ? 'Replay latest completed trail'
        : 'Replay latest saved trail';
    final nextAchievement = nextTrailAchievement(achievements);
    final goalAction = trailPulseGoalAction(
      achievements: achievements,
      lifetimeStats: lifetimeStats,
      onStartNearbyTrail: onStartNearbyTrail,
      onOpenRoute: onOpenRoute,
      onOpenProfile: onOpenProfile,
    );

    return DecoratedBox(
      key: const ValueKey('home_trail_pulse_card'),
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer.withValues(alpha: 0.52),
        borderRadius: BorderRadius.circular(JzRadius.sm),
        border: Border.all(
          color: colorScheme.primary.withValues(alpha: 0.22),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
        child: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: colorScheme.primary,
              foregroundColor: colorScheme.onPrimary,
              child: const Icon(Icons.insights_outlined, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Trail Pulse',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: JzSpacing.xxs),
                  Text(
                    trailPulseStatsLabel(
                      summary: summary,
                      savedTrails: savedTrails,
                    ),
                    key: const ValueKey('home_trail_pulse_stats'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colorScheme.onPrimaryContainer,
                      fontSize: JzTypography.label,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: JzSpacing.xxs),
                  Text(
                    trailPulseGoalLabel(
                      nextAchievement: nextAchievement,
                      latestUnlock: latestUnlock,
                    ),
                    key: const ValueKey('home_trail_pulse_goal'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colorScheme.onPrimaryContainer
                          .withValues(alpha: 0.78),
                      fontSize: JzTypography.label,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (nextAchievement != null) ...[
                    const SizedBox(height: 6),
                    LinearProgressIndicator(
                      key: const ValueKey('home_trail_pulse_goal_progress'),
                      semanticsLabel:
                          'Progress toward ${nextAchievement.title}',
                      minHeight: 4,
                      value: nextAchievement.progressRatio.clamp(0.0, 1.0),
                      backgroundColor: colorScheme.surface.withValues(
                        alpha: 0.42,
                      ),
                      color: colorScheme.primary,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ],
                ],
              ),
            ),
            if (goalAction != null) ...[
              const SizedBox(width: JzSpacing.sm),
              IconButton.filledTonal(
                key: const ValueKey('home_trail_pulse_goal_button'),
                tooltip: goalAction.tooltip,
                onPressed: goalAction.onPressed,
                icon: Icon(goalAction.icon),
              ),
            ],
            if (replaySession != null && onReplayTrail != null) ...[
              const SizedBox(width: JzSpacing.sm),
              IconButton.filledTonal(
                key: const ValueKey('home_trail_pulse_replay_button'),
                tooltip: replayTooltip,
                onPressed: () => onReplayTrail!(replaySession),
                icon: const Icon(Icons.play_arrow),
              ),
            ],
            if (onOpenProfile != null) ...[
              const SizedBox(width: JzSpacing.sm),
              IconButton.filledTonal(
                key: const ValueKey('home_trail_pulse_profile_button'),
                tooltip: 'Open trail library',
                onPressed: onOpenProfile,
                icon: const Icon(Icons.person_outline),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
