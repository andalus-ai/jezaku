import 'package:jejaku/features/ar_viewer/models/ar_memory_projection.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_placement_quality_color.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_vertical_placement_hint.dart';
import 'package:jejaku/features/ar_viewer/widgets/ar_hud_controls.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/virtual_wall/models/ar_wall.dart';
import 'package:jejaku/l10n/l10n.dart';
import 'package:jezaku_ar/jezaku_ar.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzRadius, JzSpacing, JzTypography;
import 'package:material_ui/material_ui.dart';

/// The panel for the frame the viewer is aiming at: how far and which way it
/// is, how healthy its placement is, and the actions the viewer may take.
///
/// Owner-only actions ([onDetails], [onCalibrate], [onRehang],
/// [onChangeFrame]) are null for other people's frames, so they never render.
class FocusedAnchorPanel extends StatelessWidget {
  const FocusedAnchorPanel({
    super.key,
    required this.anchor,
    required this.linkedWalls,
    required this.onOpenPhoto,
    required this.onOpenWall,
    required this.onRecenter,
    this.onDetails,
    this.onCalibrate,
    this.onRehang,
    this.onChangeFrame,
  });

  final ARMemoryProjection anchor;
  final List<ARWall> linkedWalls;
  /// Opens the frame's photo page, where friends can comment. Back returns
  /// to the AR view.
  final VoidCallback onOpenPhoto;

  /// Opens the owner's details for the frame. Non-null only for the viewer's
  /// own frames (see `FrameOwnerActions`).
  final VoidCallback? onDetails;

  /// Opens calibration. Non-null only for the viewer's own frames.
  final VoidCallback? onCalibrate;
  final ValueChanged<ARWall> onOpenWall;
  final VoidCallback onRecenter;

  /// Non-null when the frame is the viewer's own, only placed from GPS in
  /// this session, and can be re-hung on the wall the camera is aimed at.
  final VoidCallback? onRehang;

  /// Opens the frame gallery. Non-null only for the author's own frames.
  final VoidCallback? onChangeFrame;

  @override
  Widget build(BuildContext context) {
    final memory = anchor.memory;
    final projection = anchor.projection;
    final healthColor = memory.needsCalibrationReview
        ? Colors.amberAccent.shade100
        : Colors.greenAccent.shade100;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.62),
        borderRadius: BorderRadius.circular(JzRadius.sm),
        border: Border.all(color: Colors.cyanAccent.shade100),
      ),
      child: Padding(
        padding: const EdgeInsets.all(JzSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Focused anchor',
              style: TextStyle(
                color: Colors.cyanAccent,
                fontSize: JzTypography.label,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: JzSpacing.xs),
            Text(
              memory.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: JzTypography.bodyLarge,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: JzSpacing.sm),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                HudPill(
                  icon: Icons.straighten,
                  label: projection.distanceLabel,
                  color: Colors.cyanAccent.shade100,
                  tooltip: 'Distance to focused anchor',
                ),
                HudPill(
                  icon: Icons.explore_outlined,
                  label: projection.directionLabel,
                  color: Colors.lightBlueAccent.shade100,
                  tooltip: 'Direction to focused anchor',
                ),
                HudPill(
                  icon: memory.needsCalibrationReview
                      ? Icons.warning_amber
                      : Icons.check_circle_outline,
                  label: memory.anchorHealthLabel,
                  color: healthColor,
                  tooltip: 'Anchor health',
                ),
                HudPill(
                  icon: switch (projection.quality) {
                    JejakuPlacementQuality.stable => Icons.verified_outlined,
                    JejakuPlacementQuality.usable => Icons.gps_not_fixed,
                    JejakuPlacementQuality.needsCalibration =>
                      Icons.tune_outlined,
                    JejakuPlacementQuality.unreliable => Icons.warning_amber,
                  },
                  label: projection.assessment.label,
                  color: arPlacementQualityColor(projection.quality),
                  tooltip: 'Current projection assessment. This describes '
                      'the current placement estimate, not absolute '
                      'geospatial accuracy.',
                ),
              ],
            ),
            const SizedBox(height: JzSpacing.sm),
            Semantics(
              liveRegion: true,
              child: Text(
                switch (projection.quality) {
                  JejakuPlacementQuality.stable =>
                    'Projection is currently stable. Visually verify alignment '
                        'before relying on the anchor.',
                  JejakuPlacementQuality.usable =>
                    'Projection is usable but approximate. Treat its position '
                        'as a guide, not a precise alignment.',
                  JejakuPlacementQuality.needsCalibration =>
                    'Placement needs calibration. Adjust this anchor before '
                        'relying on its alignment.',
                  JejakuPlacementQuality.unreliable =>
                    'Placement is unreliable. Recenter or improve tracking '
                        'before using this anchor.',
                },
                style: TextStyle(
                  color: arPlacementQualityColor(projection.quality),
                  fontSize: JzTypography.label,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (arVerticalPlacementHint(
                  context.l10n,
                  anchor.verticalPlacement,
                ) case final heightHint?) ...[
              const SizedBox(height: JzSpacing.xs),
              Text(
                heightHint,
                key: const ValueKey('ar_focused_height_hint'),
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: JzTypography.label,
                ),
              ),
            ],
            if (onRehang != null) ...[
              const SizedBox(height: JzSpacing.sm),
              _RehangPrompt(onRehang: onRehang!),
            ],
            if (onCalibrate != null &&
                (memory.needsCalibrationReview ||
                    memory.captureMetadata.hasManualCorrection)) ...[
              const SizedBox(height: JzSpacing.sm),
              _FocusedAnchorCalibrationLine(
                memory: memory,
                onCalibrate: onCalibrate!,
              ),
            ],
            if (linkedWalls.isNotEmpty) ...[
              const SizedBox(height: 10),
              const Text(
                'Virtual walls',
                key: ValueKey('ar_linked_walls_label'),
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: JzTypography.label,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: JzSpacing.sm,
                runSpacing: JzSpacing.sm,
                children: [
                  for (final wall in linkedWalls)
                    ActionChip(
                      key: ValueKey('ar_linked_wall_${wall.id}'),
                      avatar: Icon(
                        wall.isPublic ? Icons.public : Icons.group,
                        color: Colors.black87,
                        size: 16,
                      ),
                      label: Text(
                        wall.title,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onPressed: () => onOpenWall(wall),
                      backgroundColor: Colors.cyanAccent.shade100,
                      labelStyle: const TextStyle(
                        color: Colors.black87,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(
                key: const ValueKey('focused_anchor_photo_button'),
                onPressed: onOpenPhoto,
                icon: const Icon(Icons.chat_bubble_outline),
                label: const Text('Photo & comments'),
              ),
            ),
            if (onChangeFrame != null) ...[
              const SizedBox(height: JzSpacing.sm),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  key: const ValueKey('focused_anchor_change_frame_button'),
                  onPressed: onChangeFrame,
                  icon: const Icon(Icons.filter_frames_outlined),
                  label: const Text('Change frame'),
                ),
              ),
            ],
            const SizedBox(height: JzSpacing.sm),
            LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 360;
                final detailsButton = onDetails == null
                    ? null
                    : OutlinedButton.icon(
                        onPressed: onDetails,
                        icon: const Icon(Icons.open_in_new),
                        label: const Text('Details'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white38),
                        ),
                      );
                final recenterButton = FilledButton.icon(
                  onPressed: onRecenter,
                  icon: const Icon(Icons.center_focus_strong),
                  label: const Text('Recenter'),
                );
                if (detailsButton == null) {
                  return SizedBox(width: double.infinity, child: recenterButton);
                }
                if (compact) {
                  return Wrap(
                    spacing: JzSpacing.sm,
                    runSpacing: JzSpacing.sm,
                    children: [detailsButton, recenterButton],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: detailsButton),
                    const SizedBox(width: 10),
                    Expanded(child: recenterButton),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Explains that a frame is placed from GPS only and offers to pin it to the
/// wall the camera is aimed at.
class _RehangPrompt extends StatelessWidget {
  const _RehangPrompt({required this.onRehang});

  final VoidCallback onRehang;

  @override
  Widget build(BuildContext context) {
    return Row(
      key: const ValueKey('focused_anchor_rehang_prompt'),
      children: [
        Icon(
          Icons.location_searching,
          color: Colors.amberAccent.shade100,
          size: 18,
        ),
        const SizedBox(width: JzSpacing.sm),
        Expanded(
          child: Text(
            'Placed from GPS, so it may not sit on the wall. '
            'Aim at the wall and re-hang it.',
            style: TextStyle(
              color: Colors.amberAccent.shade100,
              fontSize: JzTypography.label,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: JzSpacing.sm),
        FilledButton.tonalIcon(
          key: const ValueKey('focused_anchor_rehang_button'),
          onPressed: onRehang,
          icon: const Icon(Icons.push_pin_outlined, size: 18),
          label: const Text('Re-hang here'),
        ),
      ],
    );
  }
}

class _FocusedAnchorCalibrationLine extends StatelessWidget {
  const _FocusedAnchorCalibrationLine({
    required this.memory,
    required this.onCalibrate,
  });

  final AnchorMemory memory;
  final VoidCallback onCalibrate;

  @override
  Widget build(BuildContext context) {
    final metadata = memory.captureMetadata;
    final hasCorrection = metadata.hasManualCorrection;
    final statusColor = hasCorrection
        ? Colors.greenAccent.shade100
        : Colors.amberAccent.shade100;
    final title = hasCorrection
        ? 'Manual correction active'
        : metadata.calibrationReasonLabel;
    final subtitle = hasCorrection
        ? metadata.manualCorrectionOffsetLabel
        : metadata.calibrationGuidanceLabel;

    return Row(
      key: const ValueKey('focused_anchor_calibration_line'),
      children: [
        Icon(
          hasCorrection ? Icons.check_circle_outline : Icons.warning_amber,
          color: statusColor,
          size: 18,
        ),
        const SizedBox(width: JzSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: statusColor,
                  fontSize: JzTypography.label,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white70, fontSize: JzTypography.label),
              ),
            ],
          ),
        ),
        IconButton(
          key: const ValueKey('focused_anchor_adjust_calibration_button'),
          tooltip: 'Adjust calibration',
          onPressed: onCalibrate,
          icon: const Icon(Icons.tune),
          color: Colors.white,
          visualDensity: VisualDensity.compact,
          constraints: const BoxConstraints.tightFor(width: 48, height: 48),
        ),
      ],
    );
  }
}
