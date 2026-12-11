import 'package:jejaku/features/camera/models/capture_minimap_dot.dart';
import 'package:jejaku/features/camera/presentation/capture_minimap_filter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzRadius, JzSpacing, JzTypography;

/// The minimap filters, each with how many dots it keeps.
class MinimapFilterChips extends StatelessWidget {
  const MinimapFilterChips({
    super.key,
    required this.selectedFilter,
    required this.counts,
    required this.onSelected,
  });

  final CaptureMinimapFilter selectedFilter;
  final Map<CaptureMinimapFilter, int> counts;
  final ValueChanged<CaptureMinimapFilter> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      key: const ValueKey('minimap_filter_chips'),
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final filter in CaptureMinimapFilter.values) ...[
            _MinimapFilterPill(
              filter: filter,
              count: counts[filter] ?? 0,
              selected: selectedFilter == filter,
              onSelected: () => onSelected(filter),
            ),
            const SizedBox(width: JzSpacing.xs),
          ],
        ],
      ),
    );
  }
}

class _MinimapFilterPill extends StatelessWidget {
  const _MinimapFilterPill({
    required this.filter,
    required this.count,
    required this.selected,
    required this.onSelected,
  });

  final CaptureMinimapFilter filter;
  final int count;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    final foregroundColor = selected ? Colors.black : Colors.white;
    final backgroundColor =
        selected ? Colors.white : Colors.white.withValues(alpha: 0.1);

    return Semantics(
      button: true,
      selected: selected,
      label: 'Show ${filter.label} minimap items, $count available',
      child: GestureDetector(
        key: ValueKey('minimap_filter_${filter.name}'),
        behavior: HitTestBehavior.opaque,
        onTap: onSelected,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(JzRadius.pill),
            border: Border.all(color: Colors.white24),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            child: Text(
              '${filter.label} $count',
              style: TextStyle(
                color: foregroundColor,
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

/// Stops, effort and advisory of the trail through the filtered dots.
class MinimapTrailSummaryPanel extends StatelessWidget {
  const MinimapTrailSummaryPanel({
    super.key,
    required this.summary,
    required this.wallRouteLabel,
  });

  final CaptureMinimapTrailSummary summary;
  final String? wallRouteLabel;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Colors.white12),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: JzSpacing.sm, vertical: 6),
        child: Row(
          children: [
            const Icon(Icons.route_outlined, color: Colors.white, size: 15),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (wallRouteLabel != null)
                    Text(
                      wallRouteLabel!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.cyanAccent,
                        fontSize: JzTypography.caption,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  Text(
                    summary.startLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: JzTypography.caption,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    '${summary.farthestLabel} - ${summary.advisoryLabel}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.76),
                      fontSize: JzTypography.caption,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    summary.routeContextLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.76),
                      fontSize: JzTypography.caption,
                      fontWeight: FontWeight.w600,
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
