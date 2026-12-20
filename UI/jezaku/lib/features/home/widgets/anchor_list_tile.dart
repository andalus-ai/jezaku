import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing, JzTypography;
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/widgets/anchor_health_chip.dart';
import 'package:jejaku/features/home/widgets/anchor_media_detail_sheet.dart';
import 'package:jejaku/features/home/widgets/anchor_media_pill.dart';
import 'package:jejaku/features/home/widgets/anchor_media_preview.dart';
import 'package:jejaku/l10n/l10n.dart';

class AnchorListTile extends StatelessWidget {
  const AnchorListTile({
    super.key,
    required this.anchor,
    this.linkedWallLabel,
    this.onTap,
  });

  final AnchorMemory anchor;
  final String? linkedWallLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final mediaAttachment = anchor.mediaAttachment;

    return Card(
      margin: const EdgeInsets.only(bottom: JzSpacing.md),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(JzSpacing.md),
          child: Row(
            children: [
              SizedBox(
                width: 76,
                height: 76,
                child: AnchorMediaPreview(
                  anchor: anchor,
                  backgroundColor: colorScheme.primaryContainer,
                  foregroundColor: colorScheme.onPrimaryContainer,
                  iconSize: 32,
                ),
              ),
              const SizedBox(width: JzSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          anchor.distanceLabel,
                          style: TextStyle(
                            color: colorScheme.primary,
                            fontWeight: FontWeight.w700,
                            fontSize: JzTypography.label,
                          ),
                        ),
                        if (anchor.isPrivate) ...[
                          const SizedBox(width: JzSpacing.sm),
                          Icon(
                            Icons.lock,
                            color: colorScheme.tertiary,
                            size: 14,
                            semanticLabel: context.l10n.homeTilePrivate,
                          ),
                        ],
                        const Spacer(),
                        AnchorHealthChip(anchor: anchor, compact: true),
                      ],
                    ),
                    const SizedBox(height: JzSpacing.xs),
                    Text(
                      anchor.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: JzSpacing.xs),
                    Text(
                      anchor.caption,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colorScheme.onSurfaceVariant,
                        fontSize: JzTypography.label,
                      ),
                    ),
                    if (linkedWallLabel != null || mediaAttachment != null) ...[
                      const SizedBox(height: JzSpacing.sm),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          if (linkedWallLabel != null)
                            _LinkedWallPill(label: linkedWallLabel!),
                          if (mediaAttachment != null)
                            AnchorMediaPill(
                              attachment: mediaAttachment,
                              includeDetail: true,
                              onTap: () => showAnchorMediaDetailSheet(
                                context,
                                memory: anchor,
                              ),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: JzSpacing.sm),
                    Row(
                      children: [
                        Icon(
                          Icons.location_on,
                          color: colorScheme.outline,
                          size: 14,
                        ),
                        const SizedBox(width: JzSpacing.xs),
                        Expanded(
                          child: Text(
                            anchor.locationLabel,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: colorScheme.outline,
                              fontFamily: 'monospace',
                              fontSize: JzTypography.caption,
                            ),
                          ),
                        ),
                        Text(
                          anchor.capturedAgo,
                          style: TextStyle(
                            color: colorScheme.outline,
                            fontSize: JzTypography.caption,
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
      ),
    );
  }
}

class _LinkedWallPill extends StatelessWidget {
  const _LinkedWallPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: JzSpacing.sm, vertical: JzSpacing.xs),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.grid_view,
              color: colorScheme.onSecondaryContainer,
              size: 14,
            ),
            const SizedBox(width: JzSpacing.xs),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colorScheme.onSecondaryContainer,
                  fontSize: JzTypography.caption,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
