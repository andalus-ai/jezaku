import 'package:jejaku/features/camera/models/capture_minimap_dot.dart';
import 'package:jejaku/features/camera/models/capture_sensor_snapshot.dart';
import 'package:jejaku/features/camera/presentation/camera_presentation.dart';
import 'package:jejaku/features/camera/presentation/capture_minimap_filter.dart';
import 'package:jejaku/features/camera/services/capture_minimap_service.dart';
import 'package:jejaku/features/camera/widgets/camera_buttons.dart';
import 'package:jejaku/features/camera/widgets/capture_minimap_canvas.dart';
import 'package:jejaku/features/camera/widgets/capture_minimap_controls.dart';
import 'package:jejaku/features/camera/widgets/capture_minimap_dot_sheet.dart';
import 'package:jejaku/features/camera/widgets/capture_minimap_trail_preview.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzRadius, JzSpacing, JzTypography;

/// The collapsible minimap of memories within 100 m of the capture position,
/// with filters, a trail summary and previews of single dots and of the trail.
class CaptureMinimap extends StatelessWidget {
  const CaptureMinimap({
    super.key,
    required this.snapshot,
    required this.anchors,
    required this.wallLinkedMemoryIds,
    required this.wallTitlesByMemoryId,
    required this.isExpanded,
    required this.selectedFilter,
    required this.onFilterChanged,
    required this.onToggle,
    required this.onStartTrail,
  });

  static const _radiusMeters = 100.0;

  final CaptureSensorSnapshot snapshot;
  final List<AnchorMemory> anchors;
  final Set<String> wallLinkedMemoryIds;
  final Map<String, List<String>> wallTitlesByMemoryId;
  final bool isExpanded;
  final CaptureMinimapFilter selectedFilter;
  final ValueChanged<CaptureMinimapFilter> onFilterChanged;
  final VoidCallback onToggle;
  final ValueChanged<List<CaptureMinimapDot>> onStartTrail;

  @override
  Widget build(BuildContext context) {
    if (!isExpanded) {
      return RoundCameraButton(
        tooltip: 'Show minimap',
        icon: Icons.radar,
        onPressed: onToggle,
      );
    }

    const minimapService = CaptureMinimapService();
    final allDots = minimapService.dotsFor(
      snapshot: snapshot,
      anchors: anchors,
      radiusMeters: _radiusMeters,
    );
    final dots = [
      for (final dot in allDots)
        if (selectedFilter.matches(dot, wallLinkedMemoryIds)) dot,
    ];
    final filterCounts = {
      for (final filter in CaptureMinimapFilter.values)
        filter: allDots
            .where((dot) => filter.matches(dot, wallLinkedMemoryIds))
            .length,
    };
    final trailSummary = minimapService.trailSummaryFor(
      dots,
      wallLinkedMemoryIds: wallLinkedMemoryIds,
    );
    final wallRouteLabel = wallRouteLabelFor(
      dots: dots,
      wallTitlesByMemoryId: wallTitlesByMemoryId,
    );
    final colorScheme = Theme.of(context).colorScheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(JzRadius.sm),
        border: Border.all(color: Colors.white24),
      ),
      child: SizedBox(
        width: 168,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.radar, color: Colors.white, size: 16),
                  const SizedBox(width: 6),
                  const Expanded(
                    child: Text(
                      'Nearby media',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: JzTypography.label,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Minimize minimap',
                    onPressed: onToggle,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: 28,
                      height: 28,
                    ),
                    iconSize: 16,
                    color: Colors.white,
                    icon: const Icon(Icons.close_fullscreen),
                  ),
                ],
              ),
              const SizedBox(height: JzSpacing.xxs),
              Wrap(
                spacing: 8,
                runSpacing: 2,
                children: [
                  const Text(
                    '100 m radius',
                    style: TextStyle(color: Colors.white70, fontSize: JzTypography.caption),
                  ),
                  Text(
                    selectedFilter.countLabel(dots.length),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: JzTypography.caption,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              MinimapFilterChips(
                selectedFilter: selectedFilter,
                counts: filterCounts,
                onSelected: onFilterChanged,
              ),
              const SizedBox(height: JzSpacing.sm),
              SizedBox.square(
                dimension: 104,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: MinimapPainter(
                          dots: dots,
                          wallLinkedMemoryIds: wallLinkedMemoryIds,
                          headingDegrees: snapshot.headingDegrees,
                          colorScheme: colorScheme,
                          radiusMeters: _radiusMeters,
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: MinimapDotHitTargets(
                        dots: dots,
                        radiusMeters: _radiusMeters,
                        onTap: (dot) => showMinimapDotPreview(
                          context,
                          dot: dot,
                          wallTitles: wallTitlesByMemoryId[dot.memoryId] ??
                              const <String>[],
                          headingDegrees: snapshot.headingDegrees,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (trailSummary != null) ...[
                const SizedBox(height: JzSpacing.sm),
                MinimapTrailSummaryPanel(
                  summary: trailSummary,
                  wallRouteLabel: wallRouteLabel,
                ),
              ],
              if (dots.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  'Nearest ${dots.first.title} - '
                  '${dots.first.distanceLabel} ${dots.first.directionLabel}',
                  key: const ValueKey('minimap_nearest_dot_label'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.78),
                    fontSize: JzTypography.caption,
                  ),
                ),
              ] else ...[
                const SizedBox(height: 6),
                Text(
                  'No dots match this filter',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.78),
                    fontSize: JzTypography.caption,
                  ),
                ),
              ],
              if (dots.length > 1) ...[
                const SizedBox(height: JzSpacing.sm),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonalIcon(
                    key: const ValueKey('minimap_start_ar_trail_button'),
                    onPressed: () => showMinimapTrailPreview(
                      context,
                      dots: dots,
                      summary: trailSummary,
                      wallRouteLabel: wallRouteLabel,
                      wallTitlesByMemoryId: wallTitlesByMemoryId,
                      onStartTrail: onStartTrail,
                    ),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: JzSpacing.sm),
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.route_outlined, size: 16),
                    label: Text(
                      '${trailSummary?.stopCount ?? dots.length} stop AR trail',
                    ),
                  ),
                ),
              ],
              const SizedBox(height: JzSpacing.sm),
              const Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  MinimapLegend(color: Colors.white, label: 'You'),
                  MinimapLegend(color: Colors.lightBlueAccent, label: 'Media'),
                  MinimapLegend(
                    color: Colors.deepOrangeAccent,
                    label: 'Quality',
                  ),
                  MinimapLegend(color: Colors.amberAccent, label: 'Private'),
                  MinimapLegend(color: Colors.cyanAccent, label: 'Wall'),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
