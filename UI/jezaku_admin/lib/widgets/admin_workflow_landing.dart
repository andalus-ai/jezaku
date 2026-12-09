import 'package:jezaku_admin/models/admin_section.dart';
import 'package:jezaku_admin/models/workflow_landing.dart';
import 'package:jezaku_admin/widgets/admin_workflow_capability_card.dart';
import 'package:material_ui/material_ui.dart';

/// Landing page of an area whose backend contract is still being defined.
///
/// It lists what the area will offer and how ready each part is. It contains
/// no live records and offers no privileged actions.
class AdminWorkflowLanding extends StatelessWidget {
  const AdminWorkflowLanding({
    super.key,
    required this.section,
    required this.landing,
  });

  final AdminSection section;
  final WorkflowLanding landing;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 980),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                section.label,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 5),
              Text(
                landing.subtitle,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 18),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline, color: colors.primary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Backend integration is not connected. This page shows contract readiness only; it contains no live records and cannot perform privileged actions.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              for (final capability in landing.capabilities) ...[
                AdminWorkflowCapabilityCard(capability: capability),
                const SizedBox(height: 12),
              ],
              const SizedBox(height: 8),
              Text(
                'The owning backend must authenticate, authorize scope, validate domain rules and persist audit evidence for every privileged request.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
