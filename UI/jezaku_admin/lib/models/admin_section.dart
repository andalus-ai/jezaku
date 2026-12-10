import 'package:material_ui/material_ui.dart';

/// One management area of the console (a sidebar entry and landing page).
class AdminSection {
  const AdminSection(this.label, this.icon, this.description);

  final String label;
  final IconData icon;
  final String description;

  /// Whether [query] (case-insensitive) appears in the label or description.
  /// An empty query matches every section.
  bool matches(String query) {
    final needle = query.toLowerCase();
    return label.toLowerCase().contains(needle) ||
        description.toLowerCase().contains(needle);
  }

  /// Indexes into [sections] of the sections that match [query], in order.
  static List<int> matchingIndexes(List<AdminSection> sections, String query) {
    return [
      for (var i = 0; i < sections.length; i++)
        if (sections[i].matches(query)) i,
    ];
  }
}

/// The management areas of the console, in navigation order.
const adminSections = <AdminSection>[
  AdminSection(
    'Overview',
    Icons.space_dashboard_outlined,
    'Platform status and activity',
  ),
  AdminSection(
    'People & Access',
    Icons.manage_accounts_outlined,
    'Operators, roles and permissions',
  ),
  AdminSection(
    'Trust & Safety',
    Icons.shield_outlined,
    'Reports, moderation and restrictions',
  ),
  AdminSection(
    'Spatial Operations',
    Icons.public_outlined,
    'Places, anchors and spatial content',
  ),
  AdminSection(
    'Commerce',
    Icons.storefront_outlined,
    'Merchants, campaigns and promotions',
  ),
  AdminSection(
    'Extensions',
    Icons.extension_outlined,
    'Publishers, packages and reviews',
  ),
  AdminSection(
    'Operations',
    Icons.monitor_heart_outlined,
    'Services, jobs and diagnostics',
  ),
  AdminSection(
    'Configuration',
    Icons.tune_outlined,
    'Deployment settings and feature flags',
  ),
  AdminSection(
    'Audit',
    Icons.history_outlined,
    'Administrative activity history',
  ),
  AdminSection(
    'System',
    Icons.settings_outlined,
    'Deployment and integrations',
  ),
];
