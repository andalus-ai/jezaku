import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/states/anchor_providers.dart';

/// Reasons a person can give when reporting a memory.
const memoryReportReasons = [
  'Unsafe or inappropriate',
  'Privacy concern',
  'Spam or misleading',
];

/// Asks for confirmation, then deletes [memory] and leaves the detail screen.
void confirmDeleteMemory(
  BuildContext context,
  WidgetRef ref,
  AnchorMemory memory,
) {
  showDialog<void>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: const Text('Delete memory?'),
        content:
            Text('"${memory.title}" will be removed from nearby memories.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              ref.read(nearbyAnchorsProvider.notifier).deleteMemory(memory.id);
              Navigator.pop(dialogContext);
              Navigator.pop(context);
            },
            child: const Text('Delete'),
          ),
        ],
      );
    },
  );
}

/// Lets the person pick a reason, reports [memory] for review and confirms it.
void showReportMemoryDialog(
  BuildContext context,
  WidgetRef ref,
  AnchorMemory memory,
) {
  showDialog<void>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: const Text('Report memory'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final reason in memoryReportReasons)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.flag_outlined),
                title: Text(reason),
                onTap: () {
                  ref.read(nearbyAnchorsProvider.notifier).reportMemory(
                        memoryId: memory.id,
                        reason: reason,
                      );
                  Navigator.pop(dialogContext);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Memory reported for review.'),
                    ),
                  );
                },
              ),
          ],
        ),
      );
    },
  );
}

/// Accepts the recording quality review of [memory] and says what happened.
void acceptRecordingQualityReview(
  BuildContext context,
  WidgetRef ref,
  AnchorMemory memory,
) {
  final didUpdate = ref
      .read(nearbyAnchorsProvider.notifier)
      .markRecordingQualityReviewed(memory.id);
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: Text(
          didUpdate
              ? 'Recording quality review accepted.'
              : 'Recording quality review is already current.',
        ),
      ),
    );
}
