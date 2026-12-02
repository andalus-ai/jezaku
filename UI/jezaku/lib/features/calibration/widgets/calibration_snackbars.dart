import 'package:material_ui/material_ui.dart';

/// Says [message] with an Undo action. Pressing Undo runs [onUndo] and then
/// confirms with [restoredMessage].
void showCalibrationUndoSnackBar({
  required ScaffoldMessengerState messenger,
  required String message,
  required String restoredMessage,
  required VoidCallback onUndo,
}) {
  messenger
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () {
            onUndo();
            messenger
              ..clearSnackBars()
              ..showSnackBar(SnackBar(content: Text(restoredMessage)));
          },
        ),
      ),
    );
}
