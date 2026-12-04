import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing, JzTypography;
import 'package:jejaku/app/navigation/app_routes.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/widgets/anchor_health_chip.dart';
import 'package:jejaku/features/home/widgets/anchor_media_detail_sheet.dart';
import 'package:jejaku/features/home/widgets/anchor_media_pill.dart';
import 'package:jejaku/features/home/widgets/anchor_media_preview.dart';

/// One memory in the gallery grid: preview, distance, privacy and health badges,
/// title, age, media pill and reaction count. Tapping opens the memory.
class GalleryTile extends StatelessWidget {
  const GalleryTile({
    super.key,
    required this.anchor,
    required this.index,
  });

  final AnchorMemory anchor;
  final int index;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final mediaAttachment = anchor.mediaAttachment;
    final colors = [
      colorScheme.primaryContainer,
      colorScheme.secondaryContainer,
      colorScheme.tertiaryContainer,
      colorScheme.surfaceContainerHighest,
    ];

    return Card(
      key: ValueKey('gallery_tile_${anchor.id}'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.pushNamed(
          context,
          AppRoutes.memoryDetails,
          arguments: anchor.id,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: SizedBox(
                width: double.infinity,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: AnchorMediaPreview(
                        anchor: anchor,
                        backgroundColor: colors[index % colors.length],
                        foregroundColor: colorScheme.onPrimaryContainer,
                        borderRadius: BorderRadius.zero,
                        iconSize: 44,
                      ),
                    ),
                    Positioned(
                      top: 8,
                      left: 8,
                      child: _GalleryPill(
                        icon: Icons.near_me_outlined,
                        label: anchor.distanceLabel,
                      ),
                    ),
                    if (anchor.isPrivate)
                      const Positioned(
                        top: 8,
                        right: 8,
                        child: _GalleryIconPill(
                          icon: Icons.lock,
                          tooltip: 'Private memory',
                        ),
                      ),
                    Positioned(
                      left: 8,
                      right: 8,
                      bottom: 8,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: AnchorHealthChip(anchor: anchor, compact: true),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(JzSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    anchor.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: JzSpacing.xs),
                  Text(
                    anchor.capturedAgo,
                    style: TextStyle(
                      color: colorScheme.onSurfaceVariant,
                      fontSize: JzTypography.label,
                    ),
                  ),
                  const SizedBox(height: JzSpacing.sm),
                  if (mediaAttachment != null) ...[
                    AnchorMediaPill(
                      attachment: mediaAttachment,
                      compact: true,
                      onTap: () => showAnchorMediaDetailSheet(
                        context,
                        memory: anchor,
                      ),
                    ),
                    const SizedBox(height: JzSpacing.sm),
                  ],
                  Row(
                    children: [
                      Icon(
                        Icons.favorite_border,
                        color: colorScheme.outline,
                        size: 14,
                      ),
                      const SizedBox(width: JzSpacing.xs),
                      Text(
                        '${anchor.reactions} reactions',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colorScheme.outline,
                          fontSize: JzTypography.caption,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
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

class _GalleryPill extends StatelessWidget {
  const _GalleryPill({
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.54),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: JzSpacing.xs),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 13),
            const SizedBox(width: JzSpacing.xs),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: JzTypography.caption,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GalleryIconPill extends StatelessWidget {
  const _GalleryIconPill({
    required this.icon,
    required this.tooltip,
  });

  final IconData icon;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.54),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Padding(
          padding: const EdgeInsets.all(5),
          child: Icon(icon, color: Colors.white, size: 14),
        ),
      ),
    );
  }
}
