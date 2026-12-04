import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzRadius, JzSpacing, JzTypography;
import 'package:jejaku/features/home/models/anchor_map_point.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';

/// The strip of the nearest memories under the gallery filters, with a shortcut
/// to walk them as an AR trail.
class GallerySpatialTrail extends StatelessWidget {
  const GallerySpatialTrail({
    super.key,
    required this.points,
    required this.onOpenMemory,
    required this.onStartArTrail,
  });

  final List<AnchorMapPoint> points;
  final ValueChanged<AnchorMemory> onOpenMemory;
  final VoidCallback? onStartArTrail;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 0, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: JzSpacing.lg),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Spatial trail',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                TextButton.icon(
                  key: const ValueKey('gallery_start_ar_trail_button'),
                  onPressed: onStartArTrail,
                  icon: const Icon(Icons.explore_outlined, size: 18),
                  label: const Text('AR trail'),
                ),
                const SizedBox(width: JzSpacing.xs),
                Icon(
                  Icons.near_me_outlined,
                  color: colorScheme.primary,
                  size: 16,
                ),
                const SizedBox(width: JzSpacing.xs),
                Text(
                  'Nearest first',
                  style: TextStyle(
                    color: colorScheme.onSurfaceVariant,
                    fontSize: JzTypography.label,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: JzSpacing.sm),
                Text(
                  '${points.length} stops',
                  style: TextStyle(
                    color: colorScheme.onSurfaceVariant,
                    fontSize: JzTypography.label,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: JzSpacing.sm),
          SizedBox(
            height: 88,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: points.length,
              separatorBuilder: (context, index) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final point = points[index];
                return _GalleryTrailChip(
                  point: point,
                  onTap: () => onOpenMemory(point.memory),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _GalleryTrailChip extends StatelessWidget {
  const _GalleryTrailChip({
    required this.point,
    required this.onTap,
  });

  final AnchorMapPoint point;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final memory = point.memory;

    return SizedBox(
      width: 176,
      child: Material(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(JzRadius.sm),
        child: InkWell(
          key: ValueKey('gallery_trail_${memory.id}'),
          borderRadius: BorderRadius.circular(JzRadius.sm),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      memory.isPrivate
                          ? Icons.lock_outline
                          : Icons.place_outlined,
                      color: colorScheme.primary,
                      size: 16,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${point.distanceLabel} ${point.directionLabel}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.w800,
                          fontSize: JzTypography.label,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                Text(
                  memory.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: JzSpacing.xs),
                Text(
                  memory.anchorHealthLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colorScheme.onSurfaceVariant,
                    fontSize: JzTypography.label,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
