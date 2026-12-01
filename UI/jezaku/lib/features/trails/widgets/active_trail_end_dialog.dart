import 'package:material_ui/material_ui.dart';
import 'package:jejaku/features/trails/models/ar_trail_session.dart';

/// What the person chose in the "End active trail?" dialog.
enum ActiveTrailEndDecision {
  cancel,
  end,
  finish,
}

/// Asks what to do with the active trail [progress].
///
/// A complete trail ([canFinish]) offers to finish it for completion credit or
/// end it without credit; an incomplete one only warns that its progress is
/// removed. The dialog cannot be dismissed by tapping outside; null is only
/// returned when the route is popped by other means.
Future<ActiveTrailEndDecision?> showActiveTrailEndDialog({
  required BuildContext context,
  required ARTrailProgress progress,
  required bool canFinish,
}) {
  return showDialog<ActiveTrailEndDecision>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      return AlertDialog(
        key: const ValueKey('active_ar_trail_end_dialog'),
        title: const Text('End active trail?'),
        content: Text(
          canFinish
              ? '"${progress.session.title}" is complete. Finish it to add '
                  'the route to your completed trail library, or end it '
                  'without saving completion credit.'
              : 'This will remove progress for '
                  '"${progress.session.title}" at '
                  '${progress.currentStopLabel} '
                  '(${progress.progressLabel}). Completed and saved '
                  'trails stay in your library.',
        ),
        actions: [
          TextButton(
            key: const ValueKey('active_ar_trail_end_cancel_button'),
            onPressed: () => Navigator.of(dialogContext).pop(
              ActiveTrailEndDecision.cancel,
            ),
            child: const Text('Cancel'),
          ),
          if (canFinish)
            TextButton(
              key: const ValueKey('active_ar_trail_end_confirm_button'),
              onPressed: () => Navigator.of(dialogContext).pop(
                ActiveTrailEndDecision.end,
              ),
              child: const Text('End without credit'),
            )
          else
            FilledButton(
              key: const ValueKey('active_ar_trail_end_confirm_button'),
              onPressed: () => Navigator.of(dialogContext).pop(
                ActiveTrailEndDecision.end,
              ),
              child: const Text('End trail'),
            ),
          if (canFinish)
            FilledButton(
              key: const ValueKey('active_ar_trail_finish_instead_button'),
              onPressed: () => Navigator.of(dialogContext).pop(
                ActiveTrailEndDecision.finish,
              ),
              child: const Text('Finish trail'),
            ),
        ],
      );
    },
  );
}
