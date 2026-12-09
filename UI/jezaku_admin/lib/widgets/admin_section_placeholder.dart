import 'package:jezaku_admin/models/admin_section.dart';
import 'package:jezaku_admin/models/workflow_landing.dart';
import 'package:jezaku_admin/widgets/admin_state_label.dart';
import 'package:jezaku_admin/widgets/admin_workflow_landing.dart';
import 'package:material_ui/material_ui.dart';

/// The page of a management area: its contract-readiness landing when it has
/// one, otherwise a plain "Not implemented" explanation.
class AdminSectionPlaceholder extends StatelessWidget {
  const AdminSectionPlaceholder({super.key, required this.section});

  final AdminSection section;

  @override
  Widget build(BuildContext context) {
    final landing = WorkflowLanding.forSection(section);
    if (landing != null) {
      return AdminWorkflowLanding(section: section, landing: landing);
    }

    final colors = Theme.of(context).colorScheme;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(section.icon, size: 30, color: colors.primary),
              ),
              const SizedBox(height: 20),
              Text(
                section.label,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 8),
              Text(
                section.description,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 18),
              const AdminStateLabel(
                label: 'Not implemented',
                icon: Icons.info_outline,
              ),
              const SizedBox(height: 12),
              Text(
                'This area will be enabled when its owning Jezaku backend service exposes a documented, authorized management contract.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                      height: 1.5,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
