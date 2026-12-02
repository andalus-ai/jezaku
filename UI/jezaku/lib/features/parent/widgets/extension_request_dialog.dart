import 'package:material_ui/material_ui.dart';
import 'package:jejaku/features/parent/models/child_account.dart';
import 'package:jejaku/features/parent/presentation/parent_dashboard_presentation.dart';

/// The parent's answer to a screen-time extension request.
enum ExtensionDecision { deny, approve }

/// Shows [child]'s extension request. Resolves to the parent's decision, or
/// null when the dialog is dismissed without one (the request stays pending).
Future<ExtensionDecision?> showExtensionRequestDialog(
  BuildContext context,
  ChildAccount child,
) {
  return showDialog<ExtensionDecision>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: const Text('Extension request'),
        content: Text(extensionRequestMessage(child)),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.pop(dialogContext, ExtensionDecision.deny),
            child: const Text('Deny'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, ExtensionDecision.approve),
            child: const Text('Approve 15 min'),
          ),
        ],
      );
    },
  );
}
