import 'package:jezaku_admin/widgets/admin_activity_panel.dart';
import 'package:jezaku_admin/widgets/admin_integration_notices.dart';
import 'package:jezaku_admin/widgets/admin_management_areas.dart';
import 'package:jezaku_admin/widgets/admin_metric_card.dart';
import 'package:jezaku_admin/widgets/admin_section_heading.dart';
import 'package:material_ui/material_ui.dart';

/// The console's landing page: a connection notice, four platform signals
/// (all "Unavailable" until their integrations exist), the management areas
/// and the activity panel.
///
/// It is a plain widget: opening an area is reported through
/// [onSelectSection], so the page does not need to know who owns navigation.
class AdminOverviewPage extends StatelessWidget {
  const AdminOverviewPage({super.key, required this.onSelectSection});

  /// Opens a management area; called with its index in the section list.
  final ValueChanged<int> onSelectSection;

  /// The content never grows wider than this, so lines stay readable on very
  /// wide windows.
  static const maxContentWidth = 1440.0;

  /// How many metric cards sit side by side in [availableWidth]: four on a
  /// wide window, two on a medium one, one on a narrow one.
  static int metricColumns(double availableWidth) {
    if (availableWidth >= 1100) return 4;
    if (availableWidth >= 650) return 2;
    return 1;
  }

  /// Whether the management areas and the activity panel go side by side.
  static bool isWideLayout(double availableWidth) => availableWidth >= 900;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(28, 26, 28, 40),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: maxContentWidth),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Platform overview',
                          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.7,
                              ),
                        ),
                        const SizedBox(height: 7),
                        Text(
                          'Operational visibility for your Jezaku deployment.',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton.icon(
                    onPressed: null,
                    icon: const Icon(Icons.refresh, size: 17),
                    label: const Text('Refresh'),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              const AdminConnectionNotice(),
              const SizedBox(height: 26),
              AdminSectionHeading(
                title: 'Platform signals',
                subtitle: 'Live metrics will appear when service integrations are configured.',
              ),
              const SizedBox(height: 13),
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = metricColumns(constraints.maxWidth);
                  const gap = 14.0;
                  final width =
                      (constraints.maxWidth - gap * (columns - 1)) / columns;
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: const [
                      AdminMetricCard(
                        title: 'Service health',
                        value: 'Unavailable',
                        detail: 'Health endpoint not connected',
                        icon: Icons.monitor_heart_outlined,
                      ),
                      AdminMetricCard(
                        title: 'Pending reviews',
                        value: 'Unavailable',
                        detail: 'Moderation data not connected',
                        icon: Icons.fact_check_outlined,
                      ),
                      AdminMetricCard(
                        title: 'Active operators',
                        value: 'Unavailable',
                        detail: 'Identity data not connected',
                        icon: Icons.admin_panel_settings_outlined,
                      ),
                      AdminMetricCard(
                        title: 'Recent activity',
                        value: 'Unavailable',
                        detail: 'Audit feed not connected',
                        icon: Icons.receipt_long_outlined,
                      ),
                    ].map((card) => SizedBox(width: width, child: card)).toList(),
                  );
                },
              ),
              const SizedBox(height: 28),
              LayoutBuilder(
                builder: (context, constraints) {
                  final wide = isWideLayout(constraints.maxWidth);
                  final primary = AdminManagementAreas(onSelect: onSelectSection);
                  final secondary = const AdminActivityPanel();
                  if (!wide) {
                    return Column(
                      children: [
                        primary,
                        const SizedBox(height: 16),
                        secondary,
                      ],
                    );
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 6, child: primary),
                      const SizedBox(width: 16),
                      Expanded(flex: 4, child: secondary),
                    ],
                  );
                },
              ),
              const SizedBox(height: 26),
              const AdminFooterNote(),
            ],
          ),
        ),
      ),
    );
  }
}
