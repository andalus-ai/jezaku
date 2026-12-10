import 'package:jezaku_admin/models/admin_section.dart';
import 'package:jezaku_admin/widgets/admin_brand_mark.dart';
import 'package:material_ui/material_ui.dart';

/// Navigation between management areas.
///
/// Expanded it shows the brand, a "MANAGEMENT" heading, each area's label and
/// the integration-status note; collapsed it is a rail of icons whose tooltips
/// carry the labels. [selectedIndex] is highlighted and [onSelect] reports the
/// tapped index.
class AdminSidebar extends StatelessWidget {
  const AdminSidebar({
    super.key,
    required this.selectedIndex,
    required this.expanded,
    required this.onSelect,
    this.onToggle,
    this.sections = adminSections,
  });

  final int selectedIndex;
  final bool expanded;
  final ValueChanged<int> onSelect;

  /// Collapses or expands the sidebar. When null the expanded sidebar has no
  /// collapse button and the collapsed rail's menu button is disabled; the
  /// layout then decides the width.
  final VoidCallback? onToggle;
  final List<AdminSection> sections;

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
                  const AdminBrandMark(),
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
              itemCount: sections.length,
              itemBuilder: (context, index) {
                final item = sections[index];
                final selected = selectedIndex == index;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  // Colour, weight and the accent bar show the selection to
                  // sighted users; this tells assistive technology too.
                  child: Semantics(
                    selected: selected,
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
