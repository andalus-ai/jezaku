import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing;
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/presentation/memory_detail_presentation.dart';
import 'package:jejaku/features/home/widgets/anchor_media_pill.dart';

/// The row of status chips under a memory's caption: visibility, AR, reactions,
/// comments, sync, media type and moderation.
class MemoryStatusChips extends StatelessWidget {
  const MemoryStatusChips({super.key, required this.memory});

  final AnchorMemory memory;

  @override
  Widget build(BuildContext context) {
    final attachment = memory.mediaAttachment;

    return Wrap(
      spacing: JzSpacing.sm,
      runSpacing: JzSpacing.sm,
      children: [
        Chip(
          avatar: Icon(
            memory.isPrivate ? Icons.lock_outline : Icons.public,
            size: 18,
          ),
          label: Text(memory.isPrivate ? 'Private' : 'Public'),
        ),
        if (memory.hasArExperience)
          const Chip(
            avatar: Icon(Icons.view_in_ar, size: 18),
            label: Text('AR anchor'),
          ),
        Chip(
          avatar: const Icon(Icons.favorite_border, size: 18),
          label: Text('${memory.reactions} reactions'),
        ),
        Chip(
          avatar: Icon(
            memory.allowComments
                ? Icons.mode_comment_outlined
                : Icons.comments_disabled_outlined,
            size: 18,
          ),
          label: Text(memory.allowComments ? 'Comments on' : 'Comments off'),
        ),
        Chip(
          avatar: Icon(memorySyncIcon(memory), size: 18),
          label: Text(memory.syncStatusLabel),
        ),
        if (attachment != null)
          Chip(
            avatar: Icon(anchorMediaIconFor(attachment.type), size: 18),
            label: Text(attachment.typeLabel),
          ),
        Chip(
          avatar: Icon(
            memory.moderationStatus == AnchorModerationStatus.approved
                ? Icons.verified_outlined
                : Icons.report_outlined,
            size: 18,
          ),
          label: Text(memory.moderationStatus.label),
        ),
      ],
    );
  }
}
