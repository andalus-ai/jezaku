import 'package:jejaku/features/ar_viewer/models/ar_memory_projection.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_anchor_bubble_presentation.dart';
import 'package:jezaku_ds/jezaku_ds.dart'
    show JzRadius, JzSpacing, JzTypography;
import 'package:material_ui/material_ui.dart';

/// The compact name/distance/health chip under a frame, or the numbered stop
/// badge when the frame is part of a trail.
class ARAnchorStatusChip extends StatelessWidget {
  const ARAnchorStatusChip({
    super.key,
    required this.anchor,
    required this.isFocused,
    required this.stopNumber,
    required this.qualityColor,
  });

  final ARMemoryProjection anchor;
  final bool isFocused;
  final int? stopNumber;
  final Color qualityColor;

  @override
  Widget build(BuildContext context) {
    final memory = anchor.memory;
    final projection = anchor.projection;
    final foreground = projection.isVisible ? Colors.black87 : Colors.white;
    final secondary = projection.isVisible
        ? Colors.black54
        : Colors.white.withValues(alpha: 0.72);

    return Container(
      width: 164,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: projection.isVisible
            ? Colors.white.withValues(alpha: 0.9)
            : Colors.black.withValues(alpha: 0.62),
        borderRadius: BorderRadius.circular(JzRadius.sm),
        border: Border.all(
          color: isFocused
              ? Colors.cyanAccent.shade100
              : projection.isVisible
                  ? qualityColor
                  : Colors.white30,
          width: isFocused ? 2 : 1,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (stopNumber == null)
                Icon(
                  anchorStatusIcon(anchor, isFocused: isFocused),
                  color: foreground,
                  size: 16,
                )
              else
                Container(
                  key: ValueKey('ar_anchor_bubble_stop_${memory.id}'),
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isFocused
                        ? Colors.cyanAccent.shade100
                        : Colors.black.withValues(alpha: 0.72),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white54),
                  ),
                  child: Text(
                    '$stopNumber',
                    style: TextStyle(
                      color: isFocused ? Colors.black87 : Colors.white,
                      fontSize: JzTypography.label,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              const SizedBox(width: JzSpacing.xs),
              Expanded(
                child: Text(
                  memory.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: foreground,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: JzSpacing.xs),
          Text(
            anchorStatusLine(anchor),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: secondary,
              fontSize: JzTypography.label,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
