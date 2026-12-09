import 'package:material_ui/material_ui.dart';

import 'models/admin_section.dart';
import 'theme/admin_theme.dart';
import 'widgets/admin_activity_panel.dart';
import 'widgets/admin_integration_notices.dart';
import 'widgets/admin_management_areas.dart';
import 'widgets/admin_metric_card.dart';
import 'widgets/admin_section_heading.dart';
import 'widgets/admin_section_placeholder.dart';
import 'widgets/admin_section_search_delegate.dart';

void main() => runApp(const MyApp());

const _pageMaxWidth = 1440.0;

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  ThemeMode _themeMode = ThemeMode.light;

  void _toggleTheme() {
    setState(() {
      _themeMode =
          _themeMode == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Jezaku Admin',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      theme: AdminTheme.light(),
      darkTheme: AdminTheme.dark(),
      home: AdminHomePage(
        onToggleTheme: _toggleTheme,
        isDark: _themeMode == ThemeMode.dark,
      ),
    );
  }
}

class AdminHomePage extends StatefulWidget {
  const AdminHomePage({
    required this.onToggleTheme,
    required this.isDark,
    super.key,
  });

  final VoidCallback onToggleTheme;
  final bool isDark;

  @override
  State<AdminHomePage> createState() => _AdminHomePageState();
}

class _AdminHomePageState extends State<AdminHomePage> {
  int _selectedIndex = 0;
  bool _sidebarExpanded = true;

  void _selectSection(int index) {
    setState(() => _selectedIndex = index);
  }

  void _showUnavailable(String title, String message) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 760;
        final medium = constraints.maxWidth >= 760 &&
            constraints.maxWidth < 1120;
        final section = adminSections[_selectedIndex];

        return Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: compact,
            titleSpacing: compact ? 0 : 24,
            title: Row(
              children: [
                if (!compact) ...[
                  const _BrandMark(),
                  const SizedBox(width: 12),
                ],
                Flexible(
                  child: Text(
                    compact ? 'Jezaku Admin' : section.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
              ],
            ),
            actions: [
              if (!compact)
                const _ContextPill(
                  icon: Icons.layers_outlined,
                  label: 'Workspace not selected',
                ),
              const SizedBox(width: 8),
              const _ContextPill(
                icon: Icons.cloud_outlined,
                label: 'Environment not configured',
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Search management areas',
                onPressed: () => showSearch<AdminSection?>(
                  context: context,
                  delegate: AdminSectionSearchDelegate(
                    onSelected: (index) {
                      setState(() => _selectedIndex = index);
                    },
                  ),
                ),
                icon: const Icon(Icons.search),
              ),
              IconButton(
                tooltip: widget.isDark ? 'Switch to light theme' : 'Switch to dark theme',
                onPressed: widget.onToggleTheme,
                icon: Icon(
                  widget.isDark
                      ? Icons.light_mode_outlined
                      : Icons.dark_mode_outlined,
                ),
              ),
              IconButton(
                tooltip: 'Notifications unavailable',
                onPressed: () => _showUnavailable(
                  'Notifications unavailable',
                  'A notification service has not been connected to this console yet.',
                ),
                icon: const Icon(Icons.notifications_none_outlined),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Authentication not connected',
                onPressed: () => _showUnavailable(
                  'Authentication not connected',
                  'Operator identity and session management will be available after the approved identity integration is configured.',
                ),
                icon: const Icon(Icons.account_circle_outlined),
              ),
              const SizedBox(width: 12),
            ],
          ),
          drawer: compact
              ? Drawer(
                  child: SafeArea(
                    child: _Sidebar(
                      selectedIndex: _selectedIndex,
                      expanded: true,
                      onSelect: (index) {
                        setState(() => _selectedIndex = index);
                        Navigator.of(context).pop();
                      },
                    ),
                  ),
                )
              : null,
          body: Row(
            children: [
              if (!compact)
                SizedBox(
                  width: medium || !_sidebarExpanded ? 80 : 264,
                  child: _Sidebar(
                    selectedIndex: _selectedIndex,
                    expanded: !medium && _sidebarExpanded,
                    onSelect: (index) {
                      setState(() => _selectedIndex = index);
                    },
                    onToggle: medium
                        ? null
                        : () {
                            setState(() => _sidebarExpanded = !_sidebarExpanded);
                          },
                  ),
                ),
              if (!compact) const VerticalDivider(width: 1),
              Expanded(
                child: _selectedIndex == 0
                    ? const _OverviewPage()
                    : AdminSectionPlaceholder(section: section),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary,
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Icon(
        Icons.layers_rounded,
        color: Colors.white,
        size: 20,
      ),
    );
  }
}

class _ContextPill extends StatelessWidget {
  const _ContextPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      constraints: const BoxConstraints(maxWidth: 190),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: colors.onSurfaceVariant),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ),
        ],
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.selectedIndex,
    required this.expanded,
    required this.onSelect,
    this.onToggle,
  });

  final int selectedIndex;
  final bool expanded;
  final ValueChanged<int> onSelect;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ColoredBox(
      color: colors.surface,
      child: Column(
        children: [
          if (expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 16, 18),
              child: Row(
                children: [
                  const _BrandMark(),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'JEZAKU',
                          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.1,
                              ),
                        ),
                        Text(
                          'ADMIN CONSOLE',
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                color: colors.onSurfaceVariant,
                                letterSpacing: 0.8,
                              ),
                        ),
                      ],
                    ),
                  ),
                  if (onToggle != null)
                    IconButton(
                      tooltip: 'Collapse sidebar',
                      onPressed: onToggle,
                      icon: const Icon(Icons.chevron_left),
                    ),
                ],
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: IconButton(
                tooltip: 'Expand sidebar',
                onPressed: onToggle,
                icon: const Icon(Icons.menu_open_rounded),
              ),
            ),
          if (expanded)
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 4, 16, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'MANAGEMENT',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.25,
                    color: Color(0xFF82919A),
                  ),
                ),
              ),
            ),
          Expanded(
            child: ListView.builder(
              padding: EdgeInsets.symmetric(horizontal: expanded ? 12 : 8),
              itemCount: adminSections.length,
              itemBuilder: (context, index) {
                final item = adminSections[index];
                final selected = selectedIndex == index;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Tooltip(
                    message: expanded ? '' : item.label,
                    child: Material(
                      color: selected
                          ? colors.primaryContainer.withValues(alpha: 0.75)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => onSelect(index),
                        child: SizedBox(
                          height: 46,
                          child: Row(
                            children: [
                              SizedBox(
                                width: expanded ? 44 : 62,
                                child: Icon(
                                  item.icon,
                                  size: 20,
                                  color: selected
                                      ? colors.primary
                                      : colors.onSurfaceVariant,
                                ),
                              ),
                              if (expanded)
                                Expanded(
                                  child: Text(
                                    item.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelLarge
                                        ?.copyWith(
                                          fontWeight: selected
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                          color: selected
                                              ? colors.primary
                                              : colors.onSurface,
                                        ),
                                  ),
                                ),
                              if (expanded && selected)
                                Container(
                                  width: 3,
                                  height: 22,
                                  margin: const EdgeInsets.only(right: 9),
                                  decoration: BoxDecoration(
                                    color: colors.primary,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          if (expanded)
            Padding(
              padding: const EdgeInsets.all(14),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHighest.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline,
                      size: 17,
                      color: colors.onSurfaceVariant,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        'Backend integrations pending',
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _OverviewPage extends StatelessWidget {
  const _OverviewPage();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(28, 26, 28, 40),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _pageMaxWidth),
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
                  final columns = constraints.maxWidth >= 1100
                      ? 4
                      : constraints.maxWidth >= 650
                          ? 2
                          : 1;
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
                  final wide = constraints.maxWidth >= 900;
                  final primary = AdminManagementAreas(
                    onSelect: (index) {
                      final state = context.findAncestorStateOfType<_AdminHomePageState>();
                      state?._selectSection(index);
                    },
                  );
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
