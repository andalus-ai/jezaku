import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jejaku/features/ar_viewer/models/ar_memory_projection.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_anchor_bubble_presentation.dart';
import 'package:jejaku/features/ar_viewer/widgets/ar_anchor_media_plane.dart';
import 'package:jejaku/features/ar_viewer/widgets/ar_anchor_status_chip.dart';
import 'package:jejaku/features/home/services/anchor_media_resolver.dart';
import 'package:material_ui/material_ui.dart';

/// A frame floating in the AR view: its media plane (when it has media or
/// belongs to a wall) above a status chip. Tapping focuses it.
class ARAnchorBubble extends ConsumerWidget {
  const ARAnchorBubble({
    super.key,
    required this.anchor,
    required this.isFocused,
    required this.stopNumber,
    required this.wallTitles,
    required this.onTap,
  });

  final ARMemoryProjection anchor;
  final bool isFocused;
  final int? stopNumber;
  final List<String> wallTitles;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final memory = anchor.memory;
    final resolvedMedia = ref.watch(anchorResolvedMediaProvider(memory));
    final qualityColor = anchorBubbleQualityColor(anchor);
    final stopNumber = this.stopNumber;
    final showMediaPlane = anchorShowsMediaPlane(memory, wallTitles);
    final semanticDetails = anchorBubbleSemanticLabel(
      anchor,
      isFocused: isFocused,
      stopNumber: stopNumber,
    );

    return Semantics(
      button: true,
      excludeSemantics: true,
      label: semanticDetails,
      hint: 'Double tap to focus this anchor',
      onTap: onTap,
      child: GestureDetector(
        key: ValueKey('ar_anchor_bubble_${memory.id}'),
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showMediaPlane) ...[
              RepaintBoundary(
                key: ValueKey('ar_anchor_media_boundary_${memory.id}'),
                child: ARAnchorMediaPlane(
                  anchor: anchor,
                  resolvedMedia: resolvedMedia,
                  wallTitles: wallTitles,
                  isFocused: isFocused,
                  qualityColor: qualityColor,
                ),
              ),
              const SizedBox(height: 6),
            ],
            ARAnchorStatusChip(
              anchor: anchor,
              isFocused: isFocused,
              stopNumber: stopNumber,
              qualityColor: qualityColor,
            ),
          ],
        ),
      ),
    );
  }
}
