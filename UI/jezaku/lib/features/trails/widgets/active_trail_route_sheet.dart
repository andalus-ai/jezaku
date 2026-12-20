import 'package:jejaku/features/trails/presentation/trail_sheet_text.dart';
import 'package:jejaku/features/trails/presentation/trail_route_text.dart';
import 'package:jejaku/features/trails/models/ar_trail_route.dart';
import 'package:jejaku/features/trails/models/ar_trail_session.dart';
import 'package:jejaku/features/trails/presentation/active_trail_route_presentation.dart';
import 'package:jejaku/features/trails/presentation/trail_progress_text.dart';
import 'package:jejaku/features/trails/widgets/active_trail_route_cues.dart';
import 'package:jejaku/features/trails/widgets/active_trail_route_tiles.dart';
import 'package:jejaku/l10n/l10n.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing;
import 'package:material_ui/material_ui.dart';

class ActiveTrailRouteSheet extends StatelessWidget {
  const ActiveTrailRouteSheet({
    required this.progress,
    required this.route,
    required this.onResume,
    required this.onSelectStop,
    required this.onOpenStopDetails,
    required this.onDismiss,
    required this.onFinish,
  });

  final ARTrailProgress progress;
  final ARTrailRoute route;
  final VoidCallback onResume;
  final ValueChanged<String> onSelectStop;
  final ValueChanged<String> onOpenStopDetails;
  final VoidCallback onDismiss;
  final VoidCallback? onFinish;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final activeLeg = route.legAfterPoint(progress.currentMemoryId);
    final isRouteComplete = progress.completedStopCount >= progress.totalStops;
    final firstMissingPoint = firstMissingRoutePoint(progress, route);
    final isAtRouteEnd = progress.currentStopIndex >= progress.totalStops - 1;
    final hasMissingStopsAtRouteEnd =
        !isRouteComplete && isAtRouteEnd && firstMissingPoint != null;
    final remainingLabel = trailProgressRemainingText(l10n, progress, route);

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.82,
        ),
        child: Padding(
          key: const ValueKey('active_trail_route_sheet'),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.alt_route,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      l10n.trailSheetTitle,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: JzSpacing.xs),
              Text(
                progress.session.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  Chip(
                    avatar: const Icon(Icons.directions_walk, size: 18),
                    label: Text(route.effortText(l10n)),
                  ),
                  Chip(
                    avatar: const Icon(Icons.check_circle_outline, size: 18),
                    label: Text(progress.reachedText(l10n)),
                  ),
                  Chip(
                    avatar: const Icon(Icons.flag_outlined, size: 18),
                    label: Text(remainingLabel),
                  ),
                  Chip(
                    avatar: const Icon(Icons.explore_outlined, size: 18),
                    label: Text(route.contextText(l10n)),
                  ),
                  Chip(
                    avatar: const Icon(Icons.privacy_tip_outlined, size: 18),
                    label: Text(route.advisoryText(l10n)),
                  ),
                ],
              ),
              const SizedBox(height: JzSpacing.md),
              Text(
                currentStopText(l10n, progress, route),
                key: const ValueKey('active_trail_route_current_stop'),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              if (activeLeg != null) ...[
                const SizedBox(height: JzSpacing.xs),
                Text(
                  activeLeg.nextStopText(l10n),
                  key: const ValueKey('active_trail_route_next_leg'),
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
              if (isRouteComplete) ...[
                const SizedBox(height: 10),
                ActiveTrailCompletionCue(stopCount: progress.totalStops),
              ] else if (hasMissingStopsAtRouteEnd) ...[
                const SizedBox(height: 10),
                ActiveTrailIncompleteCue(
                  point: firstMissingPoint,
                  remainingStopCount:
                      progress.totalStops - progress.completedStopCount,
                  onSelectStop: () => onSelectStop(firstMissingPoint.memoryId),
                ),
              ],
              const SizedBox(height: JzSpacing.md),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (var index = 0;
                        index < route.points.length;
                        index++) ...[
                      ActiveTrailRouteStopTile(
                        point: route.points[index],
                        stopNumber: index + 1,
                        status: activeTrailStopStatusFor(
                          route.points[index],
                          index,
                          progress,
                        ),
                        onTap: () => onSelectStop(route.points[index].memoryId),
                        onOpenDetails: () =>
                            onOpenStopDetails(route.points[index].memoryId),
                      ),
                      if (index < route.legs.length)
                        ActiveTrailRouteLegTile(
                          leg: route.legs[index],
                          status: activeTrailLegStatusFor(route.legs[index], progress),
                        ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: JzSpacing.md),
              Row(
                children: [
                  TextButton.icon(
                    key: const ValueKey('active_trail_route_dismiss_button'),
                    onPressed: onDismiss,
                    icon: const Icon(Icons.close),
                    label: Text(l10n.trailSheetDismiss),
                  ),
                  const Spacer(),
                  if (onFinish != null) ...[
                    FilledButton.tonalIcon(
                      key: const ValueKey('active_trail_route_finish_button'),
                      onPressed: onFinish,
                      icon: const Icon(Icons.check_circle_outline),
                      label: Text(l10n.trailSheetFinish),
                    ),
                    const SizedBox(width: JzSpacing.sm),
                  ],
                  FilledButton.icon(
                    key: const ValueKey('active_trail_route_resume_button'),
                    onPressed: onResume,
                    icon: const Icon(Icons.play_arrow),
                    label: Text(l10n.homeContinueTrailResume),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
