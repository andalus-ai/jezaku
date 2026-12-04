import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing;
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/widgets/anchor_media_pill.dart';

/// Stands in for the media preview when there are no bytes to show or they
/// cannot be decoded: the media type's icon and name.
class MediaPreviewFallback extends StatelessWidget {
  const MediaPreviewFallback({super.key, required this.attachment});

  final AnchorMediaAttachment attachment;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            anchorMediaIconFor(attachment.type),
            color: colorScheme.onSurfaceVariant,
            size: 54,
          ),
          const SizedBox(height: JzSpacing.sm),
          Text(
            attachment.type == AnchorMediaType.arRecording
                ? 'Screen recording clip'
                : attachment.typeLabel,
            style: TextStyle(
              color: colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
