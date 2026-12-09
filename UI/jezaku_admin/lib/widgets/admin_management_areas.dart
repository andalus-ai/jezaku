import 'package:jezaku_admin/models/admin_section.dart';
import 'package:jezaku_admin/widgets/admin_state_label.dart';
import 'package:material_ui/material_ui.dart';

/// The overview's list of management areas after Overview itself, each one
/// opening its area. Every area is marked "Planned" until its backend
/// integration exists.
class AdminManagementAreas extends StatelessWidget {
  const AdminManagementAreas({
    super.key,
    required this.onSelect,
    this.sections = adminSections,
  });

  /// Called with the index (into [sections]) of the area the operator opens.
  final ValueChanged<int> onSelect;
  final List<AdminSection> sections;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 17, 18, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Management areas',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 5),
            Text(
              'Explore the administrative capabilities of Jezaku.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 12),
            for (var i = 1; i < sections.length; i++) ...[
              InkWell(
                borderRadius: BorderRadius.circular(9),
                onTap: () => onSelect(i),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 5),
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: colors.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Icon(
                          sections[i].icon,
                          size: 18,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              sections[i].label,
                              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              sections[i].description,
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                            ),
                          ],
                        ),
                      ),
                      const AdminStateLabel(
                        label: 'Planned',
                        icon: Icons.schedule_outlined,
                      ),
                      const SizedBox(width: 5),
                      Icon(
                        Icons.chevron_right,
                        size: 18,
                        color: colors.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
              if (i != sections.length - 1) const Divider(height: 1),
            ],
          ],
        ),
      ),
    );
  }
}
