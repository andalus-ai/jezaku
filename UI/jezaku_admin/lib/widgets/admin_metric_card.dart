import 'package:jezaku_admin/widgets/admin_state_label.dart';
import 'package:material_ui/material_ui.dart';

/// A dashboard figure with its title and a note on where it comes from.
///
/// It always carries a "Not connected" label: values are not simulated, so a
/// card never looks like live data until a backend integration supplies it.
class AdminMetricCard extends StatelessWidget {
  const AdminMetricCard({
    super.key,
    required this.title,
    required this.value,
    required this.detail,
    required this.icon,
  });

  final String title;
  final String value;
  final String detail;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: colors.primaryContainer.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, size: 19, color: colors.primary),
                ),
                const Spacer(),
                const AdminStateLabel(
                  label: 'Not connected',
                  icon: Icons.remove_circle_outline,
                ),
              ],
            ),
            const SizedBox(height: 19),
            Text(
              title,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              value,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                  ),
            ),
            const SizedBox(height: 5),
            Text(
              detail,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
