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
/// The screen owns the restriction switches and the two parent actions
/// (answering an extension request, adding a geofence); the cards and dialogs
/// live in `widgets/` and the labels and form validation in
/// `presentation/parent_dashboard_presentation.dart`.
class ChildSafetyDashboardScreen extends ConsumerStatefulWidget {
  const ChildSafetyDashboardScreen({super.key, required this.childId});

  final String childId;

  @override
  ConsumerState<ChildSafetyDashboardScreen> createState() =>
      _ChildSafetyDashboardScreenState();
}

class _ChildSafetyDashboardScreenState
    extends ConsumerState<ChildSafetyDashboardScreen> {
  bool? _blockInappropriate;
  bool? _blockStrangers;
  bool? _requireApproval;
  bool? _hidePreciseLocation;

  @override
  Widget build(BuildContext context) {
    final child = _findChild(ref.watch(childAccountsProvider));
    if (child == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Child Safety')),
        body: const Center(child: Text('Child account not found')),
      );
    }

    _blockInappropriate ??= child.restrictions.blockInappropriate;
    _blockStrangers ??= child.restrictions.blockStrangers;
    _requireApproval ??= child.restrictions.requireFriendApproval;
    _hidePreciseLocation ??= child.restrictions.hidePreciseLocation;

    return Scaffold(
      appBar: AppBar(title: Text(child.name)),
      body: ListView(
        padding: const EdgeInsets.all(JzSpacing.lg),
        children: [
          ChildLocationCard(child: child),
          const SizedBox(height: JzSpacing.md),
          ChildScreenTimeCard(
            child: child,
            onReviewExtension: () => _reviewExtensionRequest(child),
          ),
          const SizedBox(height: JzSpacing.md),
          ChildRestrictionCard(
            blockInappropriate: _blockInappropriate!,
            blockStrangers: _blockStrangers!,
            requireApproval: _requireApproval!,
            hidePreciseLocation: _hidePreciseLocation!,
            onBlockInappropriateChanged: (value) {
              setState(() => _blockInappropriate = value);
            },
            onBlockStrangersChanged: (value) {
              setState(() => _blockStrangers = value);
            },
            onRequireApprovalChanged: (value) {
              setState(() => _requireApproval = value);
            },
            onHidePreciseLocationChanged: (value) {
              setState(() => _hidePreciseLocation = value);
            },
          ),
          const SizedBox(height: JzSpacing.md),
          ChildSafeZonesCard(
            child: child,
            onAddGeofence: () => _addGeofence(child),
          ),
          const SizedBox(height: JzSpacing.md),
          ChildWeeklyStatsCard(child: child),
        ],
      ),
    );
  }

  ChildAccount? _findChild(List<ChildAccount> children) {
    for (final child in children) {
      if (child.id == widget.childId) {
        return child;
      }
    }
    return null;
  }

  Future<void> _reviewExtensionRequest(ChildAccount child) async {
    final decision = await showExtensionRequestDialog(context, child);
    if (decision == null || !mounted) {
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

  Future<void> _addGeofence(ChildAccount child) async {
    final draft = await showAddGeofenceDialog(context);
    if (draft == null || !mounted) {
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
