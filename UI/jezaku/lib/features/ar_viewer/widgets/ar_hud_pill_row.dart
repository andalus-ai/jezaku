import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jejaku/features/ar_viewer/models/ar_memory_scene_diagnostics.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_capability_pills.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_hud_counts.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_pose_source_presentation.dart';
import 'package:jejaku/features/ar_viewer/services/ar_diagnostics_presentation.dart';
import 'package:jejaku/features/ar_viewer/services/ar_pose_status.dart';
import 'package:jejaku/features/ar_viewer/widgets/ar_hud_controls.dart';
import 'package:jezaku_ar/jezaku_ar.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing;
import 'package:material_ui/material_ui.dart';

/// The status pills above the capture strip: compass and pose source, frames
/// in view and reliable, session health, frames needing review, native scene
/// status (tap for details) and what this device's AR can do.
class ARHudPillRow extends StatelessWidget {
  const ARHudPillRow({
    super.key,
    required this.poseStatus,
    required this.headingDegrees,
    required this.counts,
    required this.sceneDiagnostics,
    required this.arSessionPlan,
    required this.onOpenDiagnostics,
  });

  final ARPoseStatus poseStatus;
  final double headingDegrees;
  final ARHudCounts counts;
  final ARMemorySceneDiagnostics sceneDiagnostics;
  final AsyncValue<JejakuARSessionPlan> arSessionPlan;
  final VoidCallback onOpenDiagnostics;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: JzSpacing.sm,
      runSpacing: JzSpacing.sm,
      children: [
        HudPill(
          key: const ValueKey('ar_pose_source_hud'),
          icon: poseStatus.icon,
          label: '${headingDegrees.round()} deg · ${poseStatus.shortLabel}',
          color: poseStatus.color(colors),
          tooltip: poseStatus.sourceDetail,
        ),
        HudPill(
          icon: Icons.photo_camera,
          label: counts.inViewLabel,
          color: colors.primary,
        ),
        HudPill(
          icon: Icons.verified,
          label: counts.reliableLabel,
          color: colors.tertiary,
        ),
        if (sceneDiagnostics.hasSessionHealth)
          HudPill(
            key: const ValueKey('ar_session_health_hud'),
            icon: ARDiagnosticsPresentation.sessionHealthIcon(sceneDiagnostics),
            label: sceneDiagnostics.sessionHealthHudLabel,
            color: ARDiagnosticsPresentation.sessionHealthColor(
              sceneDiagnostics,
              colors,
            ),
            tooltip: sceneDiagnostics.sessionHealthDetailLabel,
          ),
        if (counts.review > 0)
          HudPill(
            icon: Icons.warning_amber,
            label: counts.reviewLabel,
            color: Colors.redAccent.shade100,
          ),
        HudPill(
          key: const ValueKey('ar_scene_diagnostics_hud'),
          icon: ARDiagnosticsPresentation.sceneIcon(sceneDiagnostics),
          label: sceneDiagnostics.hudStatusLabel,
          color: ARDiagnosticsPresentation.sceneColor(sceneDiagnostics, colors),
          tooltip: sceneDiagnostics.detailStatusLabel,
          onTap: onOpenDiagnostics,
        ),
        for (final pill in ARCapabilityPills.forPlan(
          arSessionPlan,
          sceneDiagnostics,
          colors,
        ))
          HudPill(
            icon: pill.icon,
            label: pill.label,
            color: pill.color,
            tooltip: pill.tooltip,
          ),
      ],
    );
  }
}
