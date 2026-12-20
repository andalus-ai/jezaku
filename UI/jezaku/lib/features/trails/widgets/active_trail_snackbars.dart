import 'package:material_ui/material_ui.dart';
import 'package:jejaku/features/trails/models/ar_trail_session.dart';
import 'package:jejaku/l10n/l10n.dart';

/// Tells the person the trail they acted on is no longer the active one.
///
/// When another trail is active, offers to resume it.
///
/// [l10n] comes from the caller's context: the messenger sits above the
/// app's localizations, so it cannot look them up itself.
void showActiveTrailChangedSnackBar({
  required ScaffoldMessengerState messenger,
  required AppLocalizations l10n,
  required ARTrailProgress? currentProgress,
  required ValueChanged<ARTrailProgress> onResume,
}) {
  final currentActiveProgress =
      currentProgress == null || currentProgress.isFinished
          ? null
          : currentProgress;
  messenger
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: Text(
          currentActiveProgress == null
              ? l10n.trailSnackChangedGone
              : l10n.trailSnackAnotherActive,
        ),
        action: currentActiveProgress == null
            ? null
            : SnackBarAction(
                label: l10n.homeContinueTrailResume,
                onPressed: () => onResume(currentActiveProgress),
              ),
      ),
    );
}

/// Says how many stops are still missing before [progress] can be finished.
void showActiveTrailNotReadySnackBar({
  required ScaffoldMessengerState messenger,
  required AppLocalizations l10n,
  required ARTrailProgress progress,
  required ValueChanged<ARTrailProgress> onResume,
}) {
  messenger
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: Text(
          l10n.trailSnackNotReady(progress.totalStops - progress.completedStopCount),
        ),
        action: SnackBarAction(
          label: l10n.homeContinueTrailResume,
          onPressed: () => onResume(progress),
        ),
      ),
    );
}

/// Confirms the active trail was ended and offers to undo it.
void showActiveTrailEndedSnackBar({
  required ScaffoldMessengerState messenger,
  required AppLocalizations l10n,
  required VoidCallback onUndo,
}) {
  messenger.showSnackBar(
    SnackBar(
      content: Text(l10n.trailSnackEnded),
      action: SnackBarAction(label: l10n.trailSnackUndo, onPressed: onUndo),
    ),
  );
}

/// Confirms an ended trail was restored and offers to resume it.
void showActiveTrailRestoredSnackBar({
  required ScaffoldMessengerState messenger,
  required AppLocalizations l10n,
  required ARTrailProgress restoredProgress,
  required ValueChanged<ARTrailProgress> onResume,
}) {
  messenger
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: Text(l10n.trailSnackRestored),
        action: SnackBarAction(
          label: l10n.homeContinueTrailResume,
          onPressed: () => onResume(restoredProgress),
        ),
      ),
    );
}
