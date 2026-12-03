import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jejaku/app/navigation/app_routes.dart';
import 'package:jejaku/features/parent/presentation/parent_dashboard_presentation.dart';
import 'package:jejaku/features/parent/screens/child_safety_dashboard_screen.dart';
import 'package:jejaku/features/parent/states/parent_providers.dart';
import 'package:jejaku/features/parent/widgets/add_child_dialog.dart';
import 'package:jejaku/features/parent/widgets/child_summary_card.dart';

/// The parent's list of child accounts with a shortcut to add one and to the
/// family safety settings. Each card opens that child's
/// [ChildSafetyDashboardScreen].
class ParentDashboardScreen extends ConsumerWidget {
  const ParentDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final children = ref.watch(childAccountsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Parental Controls'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.pushNamed(context, AppRoutes.settings),
          ),
        ],
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(JzSpacing.lg),
        itemCount: children.length,
        itemBuilder: (context, index) {
          final child = children[index];
          return ChildSummaryCard(
            child: child,
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ChildSafetyDashboardScreen(childId: child.id),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addChild(context, ref),
        icon: const Icon(Icons.person_add_alt),
        label: const Text('Add Child'),
      ),
    );
  }

  Future<void> _addChild(BuildContext context, WidgetRef ref) async {
    final draft = await showAddChildDialog(context);
    if (draft == null || !context.mounted) {
      return;
    }

    ref.read(childAccountsProvider.notifier).addChild(
          name: draft.name,
          age: draft.age,
        );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(childProfileAddedMessage(draft))),
    );
  }
}
