import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jejaku/features/ar_viewer/models/ar_memory_projection.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/services/anchor_media_resolver.dart';
import 'package:jejaku/features/home/widgets/anchor_media_pill.dart';
import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzRadius, JzSpacing, JzTypography;

/// Cards for the nearest memories drawn over the camera preview where they
/// would be seen from the capture position.
class CaptureArObjectsOverlay extends StatelessWidget {
  const CaptureArObjectsOverlay({
    super.key,
    required this.anchors,
    required this.wallTitlesByMemoryId,
  });

  final List<ARMemoryProjection> anchors;
  final Map<String, List<String>> wallTitlesByMemoryId;

  @override
  Widget build(BuildContext context) {
    if (anchors.isEmpty) {
      return const SizedBox.shrink();
    }
    final hasVisibleProjection = anchors.any(
      (anchor) => anchor.projection.isVisible,
    );
    return Stack(
      children: [
        for (var index = anchors.length - 1; index >= 0; index--)
          _CaptureProjectedObject(
            anchor: anchors[index],
            wallTitlesByMemoryId: wallTitlesByMemoryId,
            forceCenter: !hasVisibleProjection && index == 0,
          ),
      ],
    );
  }
}

class _CaptureProjectedObject extends StatelessWidget {
  const _CaptureProjectedObject({
    required this.anchor,
    required this.wallTitlesByMemoryId,
    required this.forceCenter,
  });

  final ARMemoryProjection anchor;
  final Map<String, List<String>> wallTitlesByMemoryId;
  final bool forceCenter;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: forceCenter
          ? const Alignment(0, -0.12)
          : Alignment(
              anchor.projection.alignmentX,
              anchor.projection.alignmentY,
            ),
      child: Opacity(
        opacity:
            forceCenter ? 0.96 : anchor.projection.opacity.clamp(0.64, 1.0),
        child: Transform.scale(
          scale: forceCenter ? 1.0 : anchor.projection.scale,
          child: _CaptureARObjectCard(
            anchor: anchor,
            wallTitles: wallTitlesByMemoryId[anchor.memory.id] ?? const [],
          ),
        ),
      ),
    );
  }
}

class _CaptureARObjectCard extends ConsumerWidget {
  const _CaptureARObjectCard({
    required this.anchor,
    required this.wallTitles,
  });

  final ARMemoryProjection anchor;
  final List<String> wallTitles;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final memory = anchor.memory;
    final attachment = memory.mediaAttachment;
    final resolvedMedia = ref.watch(anchorResolvedMediaProvider(memory));
    final previewBytes = resolvedMedia?.previewBytes;
    final isWall = wallTitles.isNotEmpty;
    final borderColor =
        isWall ? Colors.amberAccent.shade100 : Colors.cyanAccent.shade100;

    return Container(
      key: ValueKey('camera_ar_object_${memory.id}'),
      width: 174,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.46),
        borderRadius: BorderRadius.circular(JzRadius.sm),
        border: Border.all(color: borderColor, width: 1.4),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.30),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 104,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (previewBytes != null)
                  Image.memory(
                    previewBytes,
                    key: ValueKey('camera_ar_object_media_${memory.id}'),
                    semanticLabel: memory.photoSemanticLabel,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) {
                      return _CaptureARObjectPlaceholder(
                        attachment: attachment,
                        isWall: isWall,
                      );
                    },
                  )
                else
                  _CaptureARObjectPlaceholder(
                    key: ValueKey('camera_ar_object_media_${memory.id}'),
                    attachment: attachment,
                    isWall: isWall,
                  ),
                Positioned(
                  left: 8,
                  right: 8,
                  bottom: 8,
                  child: _CaptureARObjectDistanceBadge(anchor: anchor),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(9, 7, 9, 8),
            child: Row(
              children: [
                Icon(
                  isWall
                      ? Icons.view_column_outlined
                      : attachment == null
                          ? Icons.view_in_ar
                          : anchorMediaIconFor(attachment.type),
                  color: Colors.white,
                  size: 15,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    isWall ? wallTitles.first : memory.title,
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
}

class _CaptureARObjectPlaceholder extends StatelessWidget {
  const _CaptureARObjectPlaceholder({
    super.key,
    required this.attachment,
    required this.isWall,
  });

  final AnchorMediaAttachment? attachment;
  final bool isWall;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isWall
              ? const [Color(0xFF78350F), Color(0xFF111827)]
              : const [Color(0xFF075985), Color(0xFF111827)],
        ),
      ),
      child: Center(
        child: Icon(
          isWall
              ? Icons.view_column_outlined
              : attachment == null
                  ? Icons.view_in_ar
                  : anchorMediaIconFor(attachment!.type),
          color: Colors.white,
          size: 30,
        ),
      ),
    );
  }
}

class _CaptureARObjectDistanceBadge extends StatelessWidget {
  const _CaptureARObjectDistanceBadge({required this.anchor});

  final ARMemoryProjection anchor;

  @override
  Widget build(BuildContext context) {
    final projection = anchor.projection;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.58),
        borderRadius: BorderRadius.circular(JzRadius.pill),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: JzSpacing.sm, vertical: JzSpacing.xs),
        child: Text(
          '${projection.distanceLabel} • ${projection.directionLabel}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontSize: JzTypography.caption,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
