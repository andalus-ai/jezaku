import 'package:jejaku/features/ar_viewer/models/ar_memory_projection.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_anchor_bubble_presentation.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/services/anchor_media_resolver.dart';
import 'package:jejaku/features/home/widgets/anchor_media_pill.dart';
import 'package:jejaku/features/ar_viewer/widgets/ar_frame_card_play_badge.dart';
import 'package:jejaku/features/playback/models/playback_state.dart';
import 'package:jejaku/features/playback/presentation/playback_text.dart';
import 'package:jejaku/l10n/l10n.dart';
import 'package:jezaku_ds/jezaku_ds.dart'
    show JzRadius, JzSpacing, JzTypography;
import 'package:material_ui/material_ui.dart';

/// The floating photo/recording card of a frame, with its virtual-wall badge.
class ARAnchorMediaPlane extends StatelessWidget {
  const ARAnchorMediaPlane({
    super.key,
    required this.anchor,
    required this.resolvedMedia,
    required this.wallTitles,
    required this.isFocused,
    required this.qualityColor,
    this.video,
    this.playback,
    this.canPlay = false,
  });

  final ARMemoryProjection anchor;
  final AnchorResolvedMedia? resolvedMedia;
  final List<String> wallTitles;
  final bool isFocused;
  final Color qualityColor;

  /// The live picture of the frame's recording, shown in place of the still
  /// preview while it plays. Null shows the still.
  final Widget? video;

  /// State of the frame's player. Null until one exists.
  final PlaybackState? playback;

  /// The card can play a recording: shows the play hint on the preview.
  final bool canPlay;

  @override
  Widget build(BuildContext context) {
    final memory = anchor.memory;
    final attachment = memory.mediaAttachment;
    final previewBytes = resolvedMedia?.previewBytes;
    final width = isFocused ? 218.0 : 188.0;
    final previewHeight = isFocused ? 130.0 : 108.0;

    return Container(
      key: ValueKey('ar_floating_anchor_${memory.id}'),
      width: width,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(JzRadius.sm),
        border: Border.all(
          color: isFocused ? Colors.cyanAccent.shade100 : qualityColor,
          width: isFocused ? 2 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.24),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: previewHeight,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (video != null)
                  ColoredBox(color: Colors.black, child: video)
                else if (previewBytes != null)
                  Image.memory(
                    previewBytes,
                    key: ValueKey('ar_floating_media_${memory.id}'),
                    semanticLabel: memory.photoSemanticLabel,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) {
                      return ARAnchorMediaPlaceholder(
                        memory: memory,
                        attachment: attachment,
                      );
                    },
                  )
                else
                  ARAnchorMediaPlaceholder(
                    key: ValueKey('ar_floating_media_${memory.id}'),
                    memory: memory,
                    attachment: attachment,
                  ),
                if (canPlay && isFocused)
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: ARFrameCardPlayBadge(state: playback),
                  ),
                if (wallTitles.isNotEmpty)
                  Positioned(
                    left: 8,
                    right: 8,
                    bottom: 8,
                    child: ARAnchorWallBadge(
                      key: ValueKey('ar_floating_virtual_wall_${memory.id}'),
                      title: wallTitles.first,
                      extraCount: wallTitles.length - 1,
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 9),
            child: Row(
              children: [
                Icon(
                  attachment == null
                      ? Icons.view_in_ar
                      : anchorMediaIconFor(attachment.type),
                  color: Colors.white,
                  size: 16,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _caption(context),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: JzTypography.label,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// The line under the preview: why playback failed, or the media caption.
  String _caption(BuildContext context) {
    final state = playback;
    if (state != null && state.failure != null) {
      return playbackFailureText(context.l10n, state.failure!);
    }
    if (state?.phase == PlaybackPhase.unsupported) {
      return context.l10n.playbackUnsupported;
    }
    return anchorMediaCaption(anchor.memory.mediaAttachment, wallTitles);
  }
}

/// Stand-in while a frame's media cannot be shown (not stored, a recording,
/// or undecodable bytes).
class ARAnchorMediaPlaceholder extends StatelessWidget {
  const ARAnchorMediaPlaceholder({
    super.key,
    required this.memory,
    required this.attachment,
  });

  final AnchorMemory memory;
  final AnchorMediaAttachment? attachment;

  @override
  Widget build(BuildContext context) {
    final isRecording = attachment?.type == AnchorMediaType.arRecording;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.blueGrey.shade900,
            Colors.black,
          ],
        ),
      ),
      child: Center(
        child: Icon(
          isRecording ? Icons.video_file_outlined : Icons.photo_outlined,
          color: Colors.white70,
          size: 38,
        ),
      ),
    );
  }
}

/// Names the virtual wall a frame belongs to, `+N` when it is on more.
class ARAnchorWallBadge extends StatelessWidget {
  const ARAnchorWallBadge({
    super.key,
    required this.title,
    required this.extraCount,
  });

  final String title;
  final int extraCount;

  @override
  Widget build(BuildContext context) {
    final label = extraCount <= 0 ? title : '$title +$extraCount';
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Colors.white24),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: JzSpacing.sm,
          vertical: 5,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.view_week, color: Colors.cyanAccent, size: 14),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: JzTypography.caption,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
