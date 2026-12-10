import 'package:jezaku_admin/models/workflow_landing.dart';
import 'package:material_ui/material_ui.dart';

/// One capability of an area: icon, title, what is missing and a status chip.
class AdminWorkflowCapabilityCard extends StatelessWidget {
  const AdminWorkflowCapabilityCard({super.key, required this.capability});

  final WorkflowCapability capability;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(capability.icon, color: colors.onSurfaceVariant),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    capability.title,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 5),
                  Text(
                    capability.detail,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                  ),
                  const SizedBox(height: 9),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Chip(
                      visualDensity: VisualDensity.compact,
                      label: Text(capability.status),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
