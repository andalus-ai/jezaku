import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing, JzTextField;
import 'package:jejaku/features/parent/presentation/parent_dashboard_presentation.dart';

/// Asks for a child's name and age. Resolves to the validated draft, or null
/// when the parent cancels.
Future<ChildDraft?> showAddChildDialog(BuildContext context) {
  return showDialog<ChildDraft>(
    context: context,
    builder: (_) => const AddChildDialog(),
  );
}

class AddChildDialog extends StatefulWidget {
  const AddChildDialog({super.key});

  @override
  State<AddChildDialog> createState() => _AddChildDialogState();
}

class _AddChildDialogState extends State<AddChildDialog> {
  final _nameController = TextEditingController();
  final _ageController = TextEditingController(text: '$defaultChildAge');
  var _showNameError = false;

  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add child'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          JzTextField(
            key: const ValueKey('child_name_field'),
            controller: _nameController,
            label: 'Name',
            errorText: _showNameError ? 'Name required' : null,
            onChanged: (_) {
              if (_showNameError) {
                setState(() => _showNameError = false);
              }
            },
          ),
          const SizedBox(height: JzSpacing.md),
          JzTextField(
            key: const ValueKey('child_age_field'),
            controller: _ageController,
            keyboardType: TextInputType.number,
            label: 'Age',
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _addChild,
          child: const Text('Add'),
        ),
      ],
    );
  }

  void _addChild() {
    final draft = buildChildDraft(
      name: _nameController.text,
      ageText: _ageController.text,
    );
    if (draft == null) {
      setState(() => _showNameError = true);
      return;
    }
    Navigator.pop(context, draft);
  }
}
