import 'package:material_ui/material_ui.dart';
import 'package:jejaku/features/trails/models/ar_trail_session.dart';
import 'package:jejaku/features/trails/presentation/trail_progress_text.dart';
import 'package:jejaku/l10n/l10n.dart';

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
      final l10n = dialogContext.l10n;
      return AlertDialog(
        key: const ValueKey('active_ar_trail_end_dialog'),
        title: Text(l10n.trailEndTitle),
        content: Text(
          canFinish
              ? l10n.trailEndCompleteBody(progress.session.title)
              : l10n.trailEndIncompleteBody(
                  progress.session.title,
                  progress.stopOfText(l10n),
                  progress.reachedText(l10n),
                ),
        ),
        actions: [
          TextButton(
            key: const ValueKey('active_ar_trail_end_cancel_button'),
            onPressed: () => Navigator.of(dialogContext).pop(
              ActiveTrailEndDecision.cancel,
            ),
            child: Text(l10n.trailEndCancel),
          ),
          if (canFinish)
            TextButton(
              key: const ValueKey('active_ar_trail_end_confirm_button'),
              onPressed: () => Navigator.of(dialogContext).pop(
                ActiveTrailEndDecision.end,
              ),
              child: Text(l10n.trailEndWithoutCredit),
            )
          else
            FilledButton(
              key: const ValueKey('active_ar_trail_end_confirm_button'),
              onPressed: () => Navigator.of(dialogContext).pop(
                ActiveTrailEndDecision.end,
              ),
              child: Text(l10n.trailEndConfirm),
            ),
          if (canFinish)
            FilledButton(
              key: const ValueKey('active_ar_trail_finish_instead_button'),
              onPressed: () => Navigator.of(dialogContext).pop(
                ActiveTrailEndDecision.finish,
              ),
              child: Text(l10n.trailBannerFinish),
            ),
        ],
      );
    },
  );
}
