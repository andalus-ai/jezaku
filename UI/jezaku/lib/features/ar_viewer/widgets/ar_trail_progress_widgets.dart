import 'package:jejaku/features/ar_viewer/presentation/ar_journey_presentation.dart';
import 'package:jejaku/features/home/models/anchor_journey_step.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/trails/models/ar_trail_session.dart';
import 'package:jezaku_ds/jezaku_ds.dart'
    show JzRadius, JzSpacing, JzTypography;
import 'package:material_ui/material_ui.dart';

/// One numbered dot per stop, joined by connectors, coloured by status.
class ARTrailProgressTimeline extends StatelessWidget {
  const ARTrailProgressTimeline({
    super.key,
    required this.step,
    required this.progress,
  });

  final AnchorJourneyStep step;
  final ARTrailProgress? progress;

  @override
  Widget build(BuildContext context) {
    final statuses = trailTimelineStatuses(step, progress);

    return SingleChildScrollView(
      key: const ValueKey('ar_journey_timeline'),
      scrollDirection: Axis.horizontal,
      physics: const NeverScrollableScrollPhysics(),
      child: Row(
        children: [
          for (var index = 0; index < step.total; index++) ...[
            _TrailTimelineStop(
              stopNumber: index + 1,
              status: statuses[index],
            ),
            if (index < step.total - 1)
              _TrailTimelineConnector(
                isTrailConnectorCompleted(statuses, index),
              ),
          ],
        ],
      ),
    );
  }
}

/// Shown at the end of a trail that still has unreached stops: how many are
/// left and a shortcut to the next missing one.
class ARTrailIncompleteCue extends StatelessWidget {
  const ARTrailIncompleteCue({
    super.key,
    required this.remainingStopCount,
    required this.missingStopMemory,
    required this.missingStopSpatialLabel,
    required this.onOpenMissingStop,
  });

  final int remainingStopCount;
  final AnchorMemory? missingStopMemory;
  final String? missingStopSpatialLabel;
  final ValueChanged<String>? onOpenMissingStop;

  @override
  Widget build(BuildContext context) {
    final stopLabel = unreachedStopsLabel(remainingStopCount);
    final missingStop = missingStopMemory;
    final missingStopLabel = nextMissingStopLabel(
      missingStop,
      missingStopSpatialLabel,
    );
    final openMissingStop = onOpenMissingStop;
    final canOpenMissingStop = missingStop != null && openMissingStop != null;

    return DecoratedBox(
      key: const ValueKey('ar_journey_route_incomplete'),
      decoration: BoxDecoration(
        color: Colors.amberAccent.shade100.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(JzRadius.sm),
        border: Border.all(
          color: Colors.amberAccent.shade100.withValues(alpha: 0.42),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: JzSpacing.sm,
          vertical: 6,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.pending_actions_outlined,
              color: Colors.amberAccent.shade100,
              size: 17,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$stopLabel - visit remaining stops before finishing',
                    key: const ValueKey('ar_journey_route_incomplete_label'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.amberAccent.shade100,
                      fontSize: JzTypography.label,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (missingStopLabel != null)
                    Text(
                      missingStopLabel,
                      key: const ValueKey('ar_journey_next_missing_stop'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color:
                            Colors.amberAccent.shade100.withValues(alpha: 0.82),
                        fontSize: JzTypography.caption,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
            ),
            if (canOpenMissingStop) ...[
              const SizedBox(width: 6),
              TextButton.icon(
                key: const ValueKey('ar_journey_next_missing_stop_button'),
                onPressed: () => openMissingStop(missingStop.id),
                style: TextButton.styleFrom(
                  foregroundColor: Colors.amberAccent.shade100,
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: JzSpacing.sm),
                ),
                icon: const Icon(Icons.near_me_outlined, size: 17),
                label: const Text('Go'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Shown once every stop of the trail was reached.
class ARTrailCompletionCue extends StatelessWidget {
  const ARTrailCompletionCue({super.key, required this.stopCount});

  final int stopCount;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      key: const ValueKey('ar_journey_completion_cue'),
      decoration: BoxDecoration(
        color: Colors.greenAccent.shade100.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(JzRadius.sm),
        border: Border.all(
          color: Colors.greenAccent.shade100.withValues(alpha: 0.48),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: JzSpacing.sm,
          vertical: 6,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.check_circle_outline,
              color: Colors.greenAccent.shade100,
              size: 17,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'All $stopCount stops reached',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.greenAccent.shade100,
                      fontSize: JzTypography.label,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    'Route complete',
                    key: const ValueKey('ar_journey_route_complete'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color:
                          Colors.greenAccent.shade100.withValues(alpha: 0.86),
                      fontSize: JzTypography.caption,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrailTimelineStop extends StatelessWidget {
  const _TrailTimelineStop({
    required this.stopNumber,
    required this.status,
  });

  final int stopNumber;
  final TrailTimelineStatus status;

  @override
  Widget build(BuildContext context) {
    final isCurrent = status == TrailTimelineStatus.current;
    final isCompleted = status == TrailTimelineStatus.completed;
    final isMissing = status == TrailTimelineStatus.missing;
    final statusLabel = status.stopLabel(stopNumber);

    return Tooltip(
      message: statusLabel,
      child: Semantics(
        label: statusLabel,
        child: Container(
          key: ValueKey('ar_journey_timeline_${status.key}_stop_$stopNumber'),
          width: 22,
          height: 22,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isCurrent
                ? Colors.cyanAccent.shade100
                : isCompleted
                    ? Colors.greenAccent.shade100
                    : isMissing
                        ? Colors.amberAccent.shade100
                        : Colors.white.withValues(alpha: 0.12),
            shape: BoxShape.circle,
            border: Border.all(
              color: isCurrent || isCompleted || isMissing
                  ? Colors.transparent
                  : Colors.white38,
            ),
          ),
          child: Text(
            '$stopNumber',
            style: TextStyle(
              color: isCurrent || isCompleted || isMissing
                  ? Colors.black87
                  : Colors.white70,
              fontSize: JzTypography.caption,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ),
    );
  }
}

class _TrailTimelineConnector extends StatelessWidget {
  const _TrailTimelineConnector(this.isCompleted);

  final bool isCompleted;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 18,
      height: 2,
      color: isCompleted
          ? Colors.greenAccent.shade100
          : Colors.white.withValues(alpha: 0.2),
    );
  }
}
