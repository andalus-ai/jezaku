import 'package:material_ui/material_ui.dart';

import 'models/admin_section.dart';
import 'theme/admin_theme.dart';
import 'widgets/admin_brand_mark.dart';
import 'widgets/admin_context_pill.dart';
import 'widgets/admin_overview_page.dart';
import 'widgets/admin_section_placeholder.dart';
import 'widgets/admin_section_search_delegate.dart';
import 'widgets/admin_sidebar.dart';

void main() => runApp(const MyApp());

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
                  const AdminBrandMark(),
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
                const AdminContextPill(
                  icon: Icons.layers_outlined,
                  label: 'Workspace not selected',
                ),
              const SizedBox(width: 8),
              const AdminContextPill(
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
                    child: AdminSidebar(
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
                  child: AdminSidebar(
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
                    ? AdminOverviewPage(onSelectSection: _selectSection)
                    : AdminSectionPlaceholder(section: section),
              ),
            ],
          ),
        );
      },
    );
  }
}
