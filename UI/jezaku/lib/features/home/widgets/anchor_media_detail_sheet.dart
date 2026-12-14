import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzRadius, JzSpacing;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/presentation/anchor_media_detail_presentation.dart';
import 'package:jejaku/features/home/services/anchor_media_resolver.dart';
import 'package:jejaku/features/home/widgets/anchor_media_pill.dart';
import 'package:jejaku/features/home/widgets/anchor_media_video_player.dart';
import 'package:jejaku/features/home/widgets/ar_diagnostics_tools.dart';
import 'package:jejaku/features/home/widgets/media_detail_section.dart';
import 'package:jejaku/features/home/widgets/media_preview_fallback.dart';
import 'package:jejaku/features/sync/models/anchor_media_sync_manifest.dart';
import 'package:jejaku/features/sync/states/anchor_media_upload_queue_provider.dart';

/// Opens the media detail sheet of [memory]: preview, upload state, model and
/// AR diagnostics, and capture metadata.
Future<void> showAnchorMediaDetailSheet(
  BuildContext context, {
  required AnchorMemory memory,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) {
      return AnchorMediaDetailSheet(memory: memory);
    },
  );
}

/// What is known about the media attached to one memory, in sections. Without
/// an attachment it says so instead.
class AnchorMediaDetailSheet extends ConsumerWidget {
  const AnchorMediaDetailSheet({
    super.key,
    required this.memory,
  });

  final AnchorMemory memory;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final attachment = memory.mediaAttachment;
    final resolvedMedia = ref.watch(anchorResolvedMediaProvider(memory));
    final uploadEntries = ref.watch(anchorMediaUploadQueueProvider);
    final uploadEntry =
        attachment == null ? null : mediaUploadEntryFor(uploadEntries, memory);
    final uploadManifest = attachment == null
        ? null
        : AnchorMediaSyncManifest.fromAttachment(
            attachment,
            uploadEntry: uploadEntry,
          );

    return SafeArea(
      top: false,
      child: FractionallySizedBox(
        heightFactor: 0.88,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: attachment == null
              ? const _NoMediaBody()
              : _MediaDetailBody(
                  memory: memory,
                  attachment: attachment,
                  resolvedMedia: resolvedMedia,
                  uploadManifest: uploadManifest,
                ),
        ),
      ),
    );
  }
}

class _NoMediaBody extends StatelessWidget {
  const _NoMediaBody();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Text('No media attached'),
    );
  }
}

class _MediaDetailBody extends StatelessWidget {
  const _MediaDetailBody({
    required this.memory,
    required this.attachment,
    required this.resolvedMedia,
    required this.uploadManifest,
  });

  final AnchorMemory memory;
  final AnchorMediaAttachment attachment;
  final AnchorResolvedMedia? resolvedMedia;
  final AnchorMediaSyncManifest? uploadManifest;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final previewBytes = resolvedMedia?.previewBytes;
    final arDiagnostics = attachment.arDiagnostics;

    return ListView(
      key: ValueKey('anchor_media_detail_sheet_${memory.id}'),
      children: [
        Row(
          children: [
            CircleAvatar(
              backgroundColor: colorScheme.primaryContainer,
              foregroundColor: colorScheme.onPrimaryContainer,
              child: Icon(anchorMediaIconFor(attachment.type)),
            ),
            const SizedBox(width: JzSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    attachment.typeLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  Text(
                    attachment.detailLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: JzSpacing.lg),
        if (attachment.type == AnchorMediaType.arRecording &&
            attachment.hasFile)
          AnchorMediaVideoPlayer(
            key: ValueKey('anchor_media_video_${memory.id}'),
            filePath: attachment.filePath!,
            poster: MediaPreviewFallback(attachment: attachment),
          )
        else
          AspectRatio(
          aspectRatio: 16 / 9,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(JzRadius.sm),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest,
              ),
              child: previewBytes == null
                  ? MediaPreviewFallback(attachment: attachment)
                  : Image.memory(
                      previewBytes,
                      key: ValueKey('anchor_media_detail_preview_${memory.id}'),
                      semanticLabel: memory.photoSemanticLabel,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return MediaPreviewFallback(attachment: attachment);
                      },
                    ),
            ),
          ),
        ),
        const SizedBox(height: JzSpacing.lg),
        MediaDetailSection(
          title: 'Media',
          rows: mediaDetailRows(
            attachment: attachment,
            resolvedMedia: resolvedMedia,
            uploadManifest: uploadManifest,
          ),
        ),
        if (attachment.type == AnchorMediaType.arModel) ...[
          const SizedBox(height: JzSpacing.md),
          MediaDetailSection(
            title: '3D Object',
            rows: modelDetailRows(attachment),
          ),
        ],
        if (arDiagnostics != null && arDiagnostics.isNotEmpty) ...[
          const SizedBox(height: JzSpacing.md),
          MediaDetailSection(
            title: 'AR Diagnostics',
            rows: arDiagnosticsRows(attachment),
            trailing: [
              ArDiagnosticsCopyButton(diagnostics: arDiagnostics),
              ArDiagnosticsPayloadPreview(diagnostics: arDiagnostics),
            ],
          ),
        ],
        const SizedBox(height: JzSpacing.md),
        MediaDetailSection(
          title: 'Capture',
          rows: captureDetailRows(memory),
        ),
      ],
    );
  }
}
