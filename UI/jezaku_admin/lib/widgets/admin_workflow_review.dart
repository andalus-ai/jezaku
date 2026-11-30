import 'package:material_ui/material_ui.dart';

class AdminReviewItem {
  const AdminReviewItem({required this.label, required this.value});
  final String label;
  final String value;
}

Future<String?> showAdminWorkflowReview(
  BuildContext context, {
  required String title,
  required String consequence,
  required String scope,
  required List<AdminReviewItem> items,
  bool requireReason = true,
}) {
  return showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => _WorkflowReviewDialog(
      title: title,
      consequence: consequence,
      scope: scope,
      items: items,
      requireReason: requireReason,
    ),
  );
}

/// Owns the reason controller so it is disposed with the dialog's State, after
/// the route's exit animation. (Disposing in `showDialog(...).whenComplete`
/// runs when the route is popped, while the field is still animating out, and
/// trips "TextEditingController was used after being disposed".)
class _WorkflowReviewDialog extends StatefulWidget {
  const _WorkflowReviewDialog({
    required this.title,
    required this.consequence,
    required this.scope,
    required this.items,
    required this.requireReason,
  });

  final String title;
  final String consequence;
  final String scope;
  final List<AdminReviewItem> items;
  final bool requireReason;

  @override
  State<_WorkflowReviewDialog> createState() => _WorkflowReviewDialogState();
}

class _WorkflowReviewDialogState extends State<_WorkflowReviewDialog> {
  final _reasonController = TextEditingController();
  late bool _reasonValid = !widget.requireReason;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final requireReason = widget.requireReason;
    return AlertDialog(
      title: Text('Review ${widget.title}'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(widget.consequence),
            const SizedBox(height: 14),
            Text('Scope', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 3),
            Text(widget.scope),
            const Divider(height: 24),
            for (final item in widget.items) Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 112, child: Text(item.label, style: Theme.of(context).textTheme.labelMedium)),
                Expanded(child: Text(item.value)),
              ]),
            ),
            const SizedBox(height: 8),
            TextFormField(
              autofocus: requireReason,
              controller: _reasonController,
              minLines: 2,
              maxLines: 4,
              maxLength: 500,
              onChanged: (value) => setState(() => _reasonValid = !requireReason || value.trim().isNotEmpty),
              decoration: InputDecoration(labelText: requireReason ? 'Reason *' : 'Reason (optional)', hintText: 'Explain why this operation is required'),
            ),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(null), child: const Text('Back to edit')),
        FilledButton(
          onPressed: _reasonValid ? () => Navigator.of(context).pop(_reasonController.text.trim()) : null,
          child: const Text('Confirm review'),
        ),
      ],
    );
  }
}
