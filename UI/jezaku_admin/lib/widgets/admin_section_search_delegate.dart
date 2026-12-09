import 'package:jezaku_admin/models/admin_section.dart';
import 'package:material_ui/material_ui.dart';

/// Search over the console's management areas.
///
/// Typing filters [sections] by label and description; choosing a result
/// reports its index through [onSelected] and closes the search with the
/// section.
class AdminSectionSearchDelegate extends SearchDelegate<AdminSection?> {
  AdminSectionSearchDelegate({
    required this.onSelected,
    this.sections = adminSections,
  });

  final ValueChanged<int> onSelected;
  final List<AdminSection> sections;

  @override
  String get searchFieldLabel => 'Search management areas';

  @override
  List<Widget>? buildActions(BuildContext context) => [
        IconButton(
          tooltip: 'Clear search',
          onPressed: () => query = '',
          icon: const Icon(Icons.clear),
        ),
      ];

  @override
  Widget? buildLeading(BuildContext context) => IconButton(
        tooltip: 'Close search',
        onPressed: () => close(context, null),
        icon: const Icon(Icons.arrow_back),
      );

  @override
  Widget buildResults(BuildContext context) => _buildMatches(context);

  @override
  Widget buildSuggestions(BuildContext context) => _buildMatches(context);

  Widget _buildMatches(BuildContext context) {
    final matches = AdminSection.matchingIndexes(sections, query);
    if (matches.isEmpty) {
      return const Center(child: Text('No matching management areas'));
    }
    return ListView(
      children: [
        for (final index in matches)
          ListTile(
            leading: Icon(sections[index].icon),
            title: Text(sections[index].label),
            subtitle: Text(sections[index].description),
            onTap: () {
              onSelected(index);
              close(context, sections[index]);
            },
          ),
      ],
    );
  }
}
