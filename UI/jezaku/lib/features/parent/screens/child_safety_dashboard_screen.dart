import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jejaku/features/parent/models/child_account.dart';
import 'package:jejaku/features/parent/presentation/parent_dashboard_presentation.dart';
import 'package:jejaku/features/parent/states/parent_providers.dart';
import 'package:jejaku/features/parent/widgets/add_geofence_dialog.dart';
import 'package:jejaku/features/parent/widgets/child_location_card.dart';
import 'package:jejaku/features/parent/widgets/child_restriction_card.dart';
import 'package:jejaku/features/parent/widgets/child_safe_zones_card.dart';
import 'package:jejaku/features/parent/widgets/child_screen_time_card.dart';
import 'package:jejaku/features/parent/widgets/child_weekly_stats_card.dart';
import 'package:jejaku/features/parent/widgets/extension_request_dialog.dart';

/// One child's safety dashboard: location, screen time, restrictions,
/// geofences and weekly activity.
///
/// Holds no state of its own: every switch and action goes through
/// [childAccountsProvider], so what the screen shows is what is stored. It
/// owns the two parent actions (answering an extension request, adding a
/// geofence); the cards and dialogs live in `widgets/` and the labels and form
/// validation in `presentation/parent_dashboard_presentation.dart`.
class ChildSafetyDashboardScreen extends ConsumerWidget {
  const ChildSafetyDashboardScreen({super.key, required this.childId});

  final String childId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final child = _findChild(ref.watch(childAccountsProvider));
    if (child == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Child Safety')),
        body: const Center(child: Text('Child account not found')),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(child.name)),
      body: ListView(
        padding: const EdgeInsets.all(JzSpacing.lg),
        children: [
          ChildLocationCard(child: child),
          const SizedBox(height: JzSpacing.md),
          ChildScreenTimeCard(
            child: child,
            onReviewExtension: () =>
                _reviewExtensionRequest(context, ref, child),
          ),
          const SizedBox(height: JzSpacing.md),
          ChildRestrictionCard(
            restrictions: child.restrictions,
            onChanged: (restriction, enabled) {
              ref.read(childAccountsProvider.notifier).setRestriction(
                    childId: child.id,
                    restriction: restriction,
                    enabled: enabled,
                  );
            },
          ),
          const SizedBox(height: JzSpacing.md),
          ChildSafeZonesCard(
            child: child,
            onAddGeofence: () => _addGeofence(context, ref, child),
          ),
          const SizedBox(height: JzSpacing.md),
          ChildWeeklyStatsCard(child: child),
        ],
      ),
    );
  }

  ChildAccount? _findChild(List<ChildAccount> children) {
    for (final child in children) {
      if (child.id == childId) {
        return child;
      }
    }
    return null;
  }

  Future<void> _reviewExtensionRequest(
    BuildContext context,
    WidgetRef ref,
    ChildAccount child,
  ) async {
    final decision = await showExtensionRequestDialog(context, child);
    if (decision == null || !context.mounted) {
      return;
    }

    final controller = ref.read(childAccountsProvider.notifier);
    final String message;
    switch (decision) {
      case ExtensionDecision.deny:
        controller.denyExtensionRequest(child.id);
        message = extensionDeniedMessage(child);
      case ExtensionDecision.approve:
        controller.approveExtensionRequest(child.id);
        message = extensionApprovedMessage(child);
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _addGeofence(
    BuildContext context,
    WidgetRef ref,
    ChildAccount child,
  ) async {
    final draft = await showAddGeofenceDialog(context);
    if (draft == null || !context.mounted) {
      return;
    }

    ref.read(childAccountsProvider.notifier).addGeofence(
          childId: child.id,
          name: draft.name,
          radiusMeters: draft.radiusMeters,
          type: draft.type,
        );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(geofenceAddedMessage(draft))),
    );
  }
}
