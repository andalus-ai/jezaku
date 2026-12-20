import 'package:jejaku/features/trails/models/ar_trail_route.dart';
import 'package:jejaku/features/trails/presentation/trail_sheet_text.dart';
import 'package:jejaku/l10n/l10n.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzRadius, JzSpacing, JzTypography;
import 'package:material_ui/material_ui.dart';

class ActiveTrailIncompleteCue extends StatelessWidget {
  const ActiveTrailIncompleteCue({
    required this.point,
    required this.remainingStopCount,
    required this.onSelectStop,
  });

  final ARTrailRoutePoint point;
  final int remainingStopCount;
  final VoidCallback onSelectStop;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = context.l10n;

    return DecoratedBox(
      key: const ValueKey('active_trail_route_incomplete_cue'),
      decoration: BoxDecoration(
        color: colorScheme.tertiaryContainer.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(JzRadius.sm),
        border: Border.all(
          color: colorScheme.tertiary.withValues(alpha: 0.24),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: JzSpacing.sm),
        child: Row(
          children: [
            Icon(
              Icons.pending_actions_outlined,
              color: colorScheme.tertiary,
              size: 18,
            ),
            const SizedBox(width: JzSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.trailCueStopsLeft(remainingStopCount),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colorScheme.onTertiaryContainer,
                      fontSize: JzTypography.label,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    nextMissingStopText(l10n, point),
                    key: const ValueKey('active_trail_route_next_missing_stop'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colorScheme.onTertiaryContainer
                          .withValues(alpha: 0.82),
                      fontSize: JzTypography.caption,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            TextButton.icon(
              key:
                  const ValueKey('active_trail_route_next_missing_stop_button'),
              onPressed: onSelectStop,
              icon: const Icon(Icons.near_me_outlined, size: 18),
              label: Text(l10n.trailCueGo),
            ),
          ],
        ),
      ),
    );
  }
}

class ActiveTrailCompletionCue extends StatelessWidget {
  const ActiveTrailCompletionCue({required this.stopCount});

  final int stopCount;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = context.l10n;

    return DecoratedBox(
      key: const ValueKey('active_trail_route_completion_cue'),
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(JzRadius.sm),
        border: Border.all(
          color: colorScheme.primary.withValues(alpha: 0.22),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: JzSpacing.sm),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.check_circle_outline,
              color: colorScheme.primary,
              size: 18,
            ),
            const SizedBox(width: JzSpacing.sm),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.trailCueAllReached(stopCount),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colorScheme.onPrimaryContainer,
                      fontSize: JzTypography.label,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    l10n.trailCueReady,
                    key: const ValueKey('active_trail_route_complete'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colorScheme.onPrimaryContainer
                          .withValues(alpha: 0.82),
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
