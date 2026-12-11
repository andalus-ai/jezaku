import 'package:jejaku/features/ar_viewer/presentation/ar_journey_presentation.dart';
import 'package:jejaku/features/ar_viewer/widgets/ar_next_stop_direction_cue.dart';
import 'package:jejaku/features/ar_viewer/widgets/ar_trail_progress_widgets.dart';
import 'package:jejaku/features/home/models/anchor_journey_step.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/trails/models/ar_trail_session.dart';
import 'package:jejaku/features/virtual_wall/models/ar_wall.dart';
import 'package:jezaku_ds/jezaku_ds.dart'
    show JzRadius, JzSpacing, JzTypography;
import 'package:material_ui/material_ui.dart';

/// The journey card above the HUD: title and progress, source-wall context,
/// trail timeline and the cue that fits where the viewer is in the trail,
/// plus previous/next (and wall / finish) buttons.
class ARJourneyPanel extends StatelessWidget {
  const ARJourneyPanel({
    super.key,
    required this.step,
    required this.title,
    required this.trailProgress,
    required this.headingDegrees,
    required this.sourceWall,
    required this.sourceWallStopCount,
    required this.extraWalls,
    required this.missingStopMemory,
    required this.missingStopSpatialLabel,
    required this.onOpenSourceWall,
    required this.onOpenExtraWall,
    required this.onPrevious,
    required this.onNext,
    required this.onOpenMissingStop,
    required this.onFinish,
  });

  final AnchorJourneyStep step;
  final String? title;
  final ARTrailProgress? trailProgress;
  final double headingDegrees;
  final ARWall? sourceWall;
  final int? sourceWallStopCount;
  final List<ARWall> extraWalls;
  final AnchorMemory? missingStopMemory;
  final String? missingStopSpatialLabel;
  final VoidCallback? onOpenSourceWall;
  final ValueChanged<ARWall> onOpenExtraWall;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final ValueChanged<String>? onOpenMissingStop;
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context) {
    final title = this.title;
    final trailProgress = this.trailProgress;
    final sourceWall = this.sourceWall;
    final onOpenSourceWall = this.onOpenSourceWall;
    final status = ARJourneyStatus.of(
      step: step,
      title: title,
      progress: trailProgress,
    );
    final isSourceTrail = status.isSourceTrail;
    final isTrailComplete = status.isTrailComplete;
    final hasUnreachedStopsAtEnd = status.hasUnreachedStopsAtEnd;
    final unreachedStopCount = status.unreachedStopCount;

    return DecoratedBox(
      key: const ValueKey('ar_journey_panel'),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.56),
        borderRadius: BorderRadius.circular(JzRadius.sm),
        border: Border.all(color: Colors.white24),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: JzSpacing.md,
          vertical: 10,
        ),
        child: Row(
          children: [
            Icon(Icons.route_outlined, color: Colors.cyanAccent.shade100),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    status.headline(step, title),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: JzSpacing.xxs),
                  Text(
                    status.subtitle(step),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70),
                  ),
                  if (sourceWall != null) ...[
                    const SizedBox(height: JzSpacing.xs),
                    _JourneySourceWallChip(
                      wall: sourceWall,
                      stopCount: sourceWallStopCount,
                      totalStops: step.total,
                      extraWallCount: extraWalls.length,
                      onTap: onOpenSourceWall,
                    ),
                    if (extraWalls.isNotEmpty) ...[
                      const SizedBox(height: JzSpacing.xxs),
                      _JourneyExtraWallsRow(
                        walls: extraWalls,
                        onOpenWall: onOpenExtraWall,
                      ),
                    ],
                  ],
                  if (isSourceTrail) ...[
                    const SizedBox(height: 6),
                    ARTrailProgressTimeline(
                      step: step,
                      progress: trailProgress,
                    ),
                  ],
                  if (isSourceTrail && trailProgress != null) ...[
                    const SizedBox(height: JzSpacing.xs),
                    Text(
                      'Session ${trailProgress.progressLabel}',
                      key: const ValueKey('ar_journey_session_progress'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.8),
                        fontSize: JzTypography.label,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                  if (status.isRouteInProgress) ...[
                    const SizedBox(height: JzSpacing.xs),
                    Text(
                      step.nextLegLabel,
                      key: const ValueKey('ar_journey_route_progress'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.cyanAccent.shade100,
                        fontSize: JzTypography.label,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: JzSpacing.xxs),
                    Text(
                      step.remainingEffortLabel,
                      key: const ValueKey('ar_journey_remaining_effort'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.8),
                        fontSize: JzTypography.label,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                  if (status.isRouteInProgress) ...[
                    const SizedBox(height: 6),
                    ARNextStopDirectionCue(
                      step: step,
                      headingDegrees: headingDegrees,
                    ),
                  ],
                  if (isSourceTrail && hasUnreachedStopsAtEnd) ...[
                    const SizedBox(height: 6),
                    ARTrailIncompleteCue(
                      remainingStopCount: unreachedStopCount,
                      missingStopMemory: missingStopMemory,
                      missingStopSpatialLabel: missingStopSpatialLabel,
                      onOpenMissingStop: onOpenMissingStop,
                    ),
                  ],
                  if (isSourceTrail && isTrailComplete) ...[
                    const SizedBox(height: 6),
                    ARTrailCompletionCue(stopCount: step.total),
                  ],
                ],
              ),
            ),
            if (sourceWall != null && onOpenSourceWall != null)
              IconButton(
                key: const ValueKey('ar_journey_open_wall_button'),
                tooltip: 'Open source wall',
                onPressed: onOpenSourceWall,
                icon: const Icon(Icons.grid_view),
                color: Colors.white,
              ),
            if (isTrailComplete)
              IconButton(
                key: const ValueKey('ar_journey_finish_button'),
                tooltip: 'Finish trail',
                onPressed: onFinish,
                icon: const Icon(Icons.check_circle_outline),
                color: Colors.greenAccent.shade100,
              ),
            IconButton(
              key: const ValueKey('ar_journey_previous_button'),
              tooltip: 'Previous journey stop',
              onPressed: onPrevious,
              icon: const Icon(Icons.chevron_left),
              color: Colors.white,
            ),
            IconButton(
              key: const ValueKey('ar_journey_next_button'),
              tooltip: 'Next journey stop',
              onPressed: onNext,
              icon: const Icon(Icons.chevron_right),
              color: Colors.white,
            ),
          ],
        ),
      ),
    );
  }
}

class _JourneySourceWallChip extends StatelessWidget {
  const _JourneySourceWallChip({
    required this.wall,
    required this.stopCount,
    required this.totalStops,
    required this.extraWallCount,
    required this.onTap,
  });

  final ARWall wall;
  final int? stopCount;
  final int totalStops;
  final int extraWallCount;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final coverageLabel = wallCoverageLabel(
      stopCount: stopCount,
      totalStops: totalStops,
      extraWallCount: extraWallCount,
    );
    final label = coverageLabel == null
        ? 'Wall context ${wall.title}'
        : 'Wall context ${wall.title} - $coverageLabel';
    final foreground = Colors.cyanAccent.shade100;

    return Tooltip(
      message: 'Open ${wall.title}',
      child: Semantics(
        button: onTap != null,
        label: label,
        child: GestureDetector(
          key: const ValueKey('ar_journey_source_wall_chip'),
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.grid_view, color: foreground, size: 14),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  key: const ValueKey('ar_journey_source_wall_label'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: foreground,
                    fontSize: JzTypography.label,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _JourneyExtraWallsRow extends StatelessWidget {
  const _JourneyExtraWallsRow({
    required this.walls,
    required this.onOpenWall,
  });

  final List<ARWall> walls;
  final ValueChanged<ARWall> onOpenWall;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      key: const ValueKey('ar_journey_extra_walls_row'),
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          Text(
            'Also',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.72),
              fontSize: JzTypography.caption,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 5),
          for (var index = 0; index < walls.length; index++) ...[
            _JourneyExtraWallChip(
              wall: walls[index],
              onTap: () => onOpenWall(walls[index]),
            ),
            if (index < walls.length - 1) const SizedBox(width: JzSpacing.xs),
          ],
        ],
      ),
    );
  }
}

class _JourneyExtraWallChip extends StatelessWidget {
  const _JourneyExtraWallChip({
    required this.wall,
    required this.onTap,
  });

  final ARWall wall;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Open ${wall.title}',
      child: GestureDetector(
        key: ValueKey('ar_journey_extra_wall_${wall.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(JzRadius.pill),
            border: Border.all(color: Colors.white24),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            child: Text(
              wall.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.84),
                fontSize: JzTypography.caption,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
