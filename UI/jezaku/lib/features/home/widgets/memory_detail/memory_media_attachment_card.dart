import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/presentation/memory_detail_presentation.dart';
import 'package:jejaku/features/home/services/anchor_media_resolver.dart';
import 'package:jejaku/features/home/widgets/anchor_media_detail_sheet.dart';
import 'package:jejaku/features/home/widgets/anchor_media_pill.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing;
import 'package:material_ui/material_ui.dart';

class MemoryMediaAttachmentCard extends StatelessWidget {
  const MemoryMediaAttachmentCard({
    required this.memory,
    required this.attachment,
    this.resolvedMedia,
  });

  final AnchorMemory memory;
  final AnchorMediaAttachment attachment;
  final AnchorResolvedMedia? resolvedMedia;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final filePath = attachment.filePath;
    final mediaId = resolvedMedia?.mediaId ?? attachment.mediaId;
    final storagePath = resolvedMedia?.storagePath ?? attachment.storagePath;
    final byteLength = resolvedMedia?.storedByteLength;
    final availabilityLabel =
        resolvedMedia?.availabilityLabel ??
        mediaAttachmentAvailabilityLabel(attachment);

    return Card(
      key: const ValueKey('memory_media_attachment_card'),
      child: Padding(
        padding: const EdgeInsets.all(JzSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  anchorMediaIconFor(attachment.type),
                  color: colorScheme.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    attachment.typeLabel,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: JzSpacing.sm),
            Text(attachment.detailLabel),
            const SizedBox(height: JzSpacing.sm),
            MemoryMediaMetadataRow(
              icon: mediaAvailabilityIcon(resolvedMedia),
              text: availabilityLabel,
            ),
            if (mediaId != null && mediaId.isNotEmpty) ...[
              const SizedBox(height: JzSpacing.sm),
              MemoryMediaMetadataRow(
                icon: Icons.tag_outlined,
                text: mediaId,
              ),
            ],
            if (storagePath != null && storagePath.isNotEmpty) ...[
              const SizedBox(height: 6),
              MemoryMediaMetadataRow(
                icon: Icons.storage_outlined,
                text: storagePath,
              ),
            ],
            if (byteLength != null && byteLength > 0) ...[
              const SizedBox(height: 6),
              MemoryMediaMetadataRow(
                icon: Icons.data_object_outlined,
                text: formatMediaByteLength(byteLength),
              ),
            ],
            if (filePath != null && filePath.isNotEmpty) ...[
              const SizedBox(height: JzSpacing.sm),
              Text(
                filePath,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: colorScheme.onSurfaceVariant),
              ),
            ],
            const SizedBox(height: JzSpacing.md),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                key: ValueKey('memory_media_inspect_${memory.id}'),
                onPressed: () => showAnchorMediaDetailSheet(
                  context,
                  memory: memory,
                ),
                icon: const Icon(Icons.info_outline),
                label: const Text('Inspect Media'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class MemoryMediaMetadataRow extends StatelessWidget {
  const MemoryMediaMetadataRow({
    required this.icon,
    required this.text,
  });

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Row(
      children: [
        Icon(icon, size: 16, color: colorScheme.onSurfaceVariant),
        const SizedBox(width: JzSpacing.sm),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: colorScheme.onSurfaceVariant),
          ),
        ),
      ],
    );
  }
}
