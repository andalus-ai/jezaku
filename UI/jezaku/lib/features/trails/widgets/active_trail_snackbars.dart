import 'package:material_ui/material_ui.dart';
import 'package:jejaku/features/trails/models/ar_trail_session.dart';
import 'package:jejaku/features/trails/presentation/active_trail_route_presentation.dart';

/// Tells the person the trail they acted on is no longer the active one.
///
/// When another trail is active, offers to resume it.
void showActiveTrailChangedSnackBar({
  required ScaffoldMessengerState messenger,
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
              ? 'Active trail already changed.'
              : 'Another AR trail is already active.',
        ),
        action: currentActiveProgress == null
            ? null
            : SnackBarAction(
                label: 'Resume',
                onPressed: () => onResume(currentActiveProgress),
              ),
      ),
    );
}

/// Says how many stops are still missing before [progress] can be finished.
void showActiveTrailNotReadySnackBar({
  required ScaffoldMessengerState messenger,
  required ARTrailProgress progress,
  required ValueChanged<ARTrailProgress> onResume,
}) {
  messenger
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: Text(activeTrailNotReadyMessage(progress)),
        action: SnackBarAction(
          label: 'Resume',
          onPressed: () => onResume(progress),
        ),
      ),
    );
}

/// Confirms the active trail was ended and offers to undo it.
void showActiveTrailEndedSnackBar({
  required ScaffoldMessengerState messenger,
  required VoidCallback onUndo,
}) {
  messenger.showSnackBar(
    SnackBar(
      content: const Text('Active trail ended.'),
      action: SnackBarAction(label: 'Undo', onPressed: onUndo),
    ),
  );
}

/// Confirms an ended trail was restored and offers to resume it.
void showActiveTrailRestoredSnackBar({
  required ScaffoldMessengerState messenger,
  required ARTrailProgress restoredProgress,
  required ValueChanged<ARTrailProgress> onResume,
}) {
  messenger
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: const Text('Active trail restored.'),
        action: SnackBarAction(
          label: 'Resume',
          onPressed: () => onResume(restoredProgress),
        ),
      ),
    );
}
