import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing, JzTextField;
import 'package:jejaku/features/parent/models/child_account.dart';
import 'package:jejaku/features/parent/presentation/parent_dashboard_presentation.dart';

/// Asks for a geofence's name, radius and type. Resolves to the validated
/// draft, or null when the parent cancels.
Future<GeofenceDraft?> showAddGeofenceDialog(BuildContext context) {
  return showDialog<GeofenceDraft>(
    context: context,
    builder: (_) => const AddGeofenceDialog(),
  );
}

class AddGeofenceDialog extends StatefulWidget {
  const AddGeofenceDialog({super.key});

  @override
  State<AddGeofenceDialog> createState() => _AddGeofenceDialogState();
}

class _AddGeofenceDialogState extends State<AddGeofenceDialog> {
  final _nameController = TextEditingController();
  final _radiusController =
      TextEditingController(text: '$defaultGeofenceRadiusMeters');
  var _selectedType = GeoFenceType.safe;
  var _showNameError = false;

  @override
  void dispose() {
    _nameController.dispose();
    _radiusController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add geofence'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          JzTextField(
            key: const ValueKey('geofence_name_field'),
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
            key: const ValueKey('geofence_radius_field'),
            controller: _radiusController,
            keyboardType: TextInputType.number,
            label: 'Radius meters',
          ),
          const SizedBox(height: JzSpacing.md),
          DropdownButtonFormField<GeoFenceType>(
            initialValue: _selectedType,
            decoration: const InputDecoration(labelText: 'Type'),
            items: [
              for (final type in GeoFenceType.values)
                DropdownMenuItem(
                  value: type,
                  child: Text(geofenceTypeLabel(type)),
                ),
            ],
            onChanged: (value) {
              if (value == null) {
                return;
              }
              setState(() => _selectedType = value);
            },
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _save,
          child: const Text('Save'),
        ),
      ],
    );
  }

  void _save() {
    final draft = buildGeofenceDraft(
      name: _nameController.text,
      radiusText: _radiusController.text,
      type: _selectedType,
    );
    if (draft == null) {
      setState(() => _showNameError = true);
      return;
    }
    Navigator.pop(context, draft);
  }
}
