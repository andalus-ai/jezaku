import 'package:jejaku/features/camera/models/capture_minimap_dot.dart';
import 'package:jejaku/features/camera/presentation/camera_presentation.dart';
import 'package:jejaku/features/trails/models/ar_trail_route.dart';
import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing, JzTypography;

/// Opens the trail preview sheet for [dots]: the route, its effort and
/// advisories, each stop with its walls and each leg. "Start AR trail" closes
/// the sheet and calls [onStartTrail] with the same [dots].
void showMinimapTrailPreview(
  BuildContext context, {
  required List<CaptureMinimapDot> dots,
  required CaptureMinimapTrailSummary? summary,
  required String? wallRouteLabel,
  required Map<String, List<String>> wallTitlesByMemoryId,
  required ValueChanged<List<CaptureMinimapDot>> onStartTrail,
}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) {
      final theme = Theme.of(sheetContext);
      final colorScheme = theme.colorScheme;
      final route = summary?.route ??
          const ARTrailRouteService().routeFor(
            points: trailRoutePointsForDots(dots),
          );

      return SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(sheetContext).height * 0.82,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.route_outlined,
                              color: colorScheme.primary,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Preview AR trail',
                                style: theme.textTheme.titleLarge,
                              ),
                            ),
                          ],
                        ),
                        if (wallRouteLabel != null) ...[
                          const SizedBox(height: JzSpacing.xs),
                          Text(
                            wallRouteLabel,
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: colorScheme.primary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            Chip(
                              avatar: const Icon(
                                Icons.flag_outlined,
                                size: 18,
                              ),
                              label: Text('${dots.length} stops'),
                            ),
                            if (summary != null)
                              Chip(
                                avatar: const Icon(
                                  Icons.directions_walk,
                                  size: 18,
                                ),
                                label: Text(summary.routeEffortLabel),
                              ),
                            if (summary != null)
                              Chip(
                                avatar: const Icon(
                                  Icons.explore_outlined,
                                  size: 18,
                                ),
                                label: Text(summary.routeContextLabel),
                              ),
                            if (summary != null)
                              Chip(
                                avatar: const Icon(
                                  Icons.privacy_tip_outlined,
                                  size: 18,
                                ),
                                label: Text(summary.advisoryLabel),
                              ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        for (var index = 0; index < dots.length; index++) ...[
                          _TrailPreviewStopTile(
                            stopNumber: index + 1,
                            dot: dots[index],
                            wallTitles:
                                wallTitlesByMemoryId[dots[index].memoryId] ??
                                    const <String>[],
                          ),
                          if (index < dots.length - 1) ...[
                            _TrailPreviewLegTile(
                              leg: route.legs[index],
                            ),
                            const Divider(height: 1),
                          ],
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: JzSpacing.lg),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    key: const ValueKey('minimap_confirm_ar_trail_button'),
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      onStartTrail(dots);
                    },
                    icon: const Icon(Icons.view_in_ar),
                    label: const Text('Start AR trail'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _TrailPreviewStopTile extends StatelessWidget {
  const _TrailPreviewStopTile({
    required this.stopNumber,
    required this.dot,
    required this.wallTitles,
  });

  final int stopNumber;
  final CaptureMinimapDot dot;
  final List<String> wallTitles;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final statusLabel = dot.hasRecordingQualityIssue
        ? 'Quality issue'
        : dot.needsCalibrationReview
            ? 'Review placement'
            : dot.isPrivate
                ? 'Private stop'
                : 'Public stop';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 15,
            backgroundColor: colorScheme.primaryContainer,
            foregroundColor: colorScheme.onPrimaryContainer,
            child: Text('$stopNumber'),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Stop $stopNumber ${dot.title}',
                  key: ValueKey('trail_preview_stop_${dot.memoryId}'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: JzSpacing.xxs),
                Text(
                  '${dot.distanceLabel} ${dot.directionLabel} - '
                  '${dot.anchorHealthLabel}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    Chip(
                      avatar: Icon(
                        dot.hasRecordingQualityIssue
                            ? Icons.warning_amber_rounded
                            : dot.isPrivate
                                ? Icons.lock_outline
                                : Icons.public,
                        size: 16,
                      ),
                      label: Text(statusLabel),
                      visualDensity: VisualDensity.compact,
                    ),
                    if (dot.recordingQualitySummaryLabel != null)
                      Chip(
                        avatar: const Icon(
                          Icons.speed,
                          size: 16,
                        ),
                        label: Text(dot.recordingQualitySummaryLabel!),
                        visualDensity: VisualDensity.compact,
                      ),
                    for (final wallTitle in wallTitles)
                      Chip(
                        avatar: const Icon(Icons.grid_view, size: 16),
                        label: Text(wallTitle),
                        visualDensity: VisualDensity.compact,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TrailPreviewLegTile extends StatelessWidget {
  const _TrailPreviewLegTile({
    required this.leg,
  });

  final ARTrailRouteLeg leg;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(left: 40, top: JzSpacing.xxs, bottom: JzSpacing.xxs),
      child: Row(
        children: [
          Icon(
            Icons.turn_slight_right,
            color: colorScheme.primary,
            size: 16,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              leg.nextStopLabel,
              key: ValueKey(
                'trail_preview_leg_'
                '${leg.from.memoryId}_${leg.to.memoryId}',
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: colorScheme.onSurfaceVariant,
                fontSize: JzTypography.label,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
