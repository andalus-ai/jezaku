import 'package:jejaku/app/navigation/app_routes.dart';
import 'package:jejaku/features/ar_viewer/models/ar_memory_projection.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_placement_quality_color.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing, JzTypography;
import 'package:material_ui/material_ui.dart';

/// Opens the AR viewer's list of projected anchors (or wall-trail stops) as a
/// bottom sheet. Choosing a row closes the sheet and calls [onFocusAnchor].
Future<void> showARAnchorSheet(
  BuildContext context, {
  required List<ARMemoryProjection> anchors,
  required String? focusedMemoryId,
  required bool isWallTrail,
  required ValueChanged<ARMemoryProjection> onFocusAnchor,
  String? journeyTitle,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: const Color(0xFF0F172A),
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) {
      return ARAnchorSheet(
        anchors: anchors,
        focusedMemoryId: focusedMemoryId,
        isWallTrail: isWallTrail,
        journeyTitle: journeyTitle,
        onFocusAnchor: (anchor) {
          Navigator.pop(sheetContext);
          onFocusAnchor(anchor);
        },
      );
    },
  );
}

/// Sheet body: a header (with a stop-count chip for wall trails) and one
/// [ARProjectedAnchorTile] per anchor.
class ARAnchorSheet extends StatelessWidget {
  const ARAnchorSheet({
    super.key,
    required this.anchors,
    required this.focusedMemoryId,
    required this.isWallTrail,
    required this.onFocusAnchor,
    this.journeyTitle,
  });

  final List<ARMemoryProjection> anchors;
  final String? focusedMemoryId;
  final bool isWallTrail;
  final String? journeyTitle;
  final ValueChanged<ARMemoryProjection> onFocusAnchor;

  @override
  Widget build(BuildContext context) {
    final title = journeyTitle;
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.56,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isWallTrail ? 'Wall trail stops' : 'Projected anchors',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (isWallTrail)
                    Chip(
                      key: const ValueKey('ar_trail_sheet_count'),
                      visualDensity: VisualDensity.compact,
                      avatar: const Icon(Icons.route_outlined, size: 16),
                      label: Text('${anchors.length} stops'),
                      backgroundColor: Colors.cyanAccent.shade100,
                    ),
                ],
              ),
              if (isWallTrail && title != null) ...[
                const SizedBox(height: JzSpacing.xs),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70),
                ),
              ],
              const SizedBox(height: JzSpacing.sm),
              Expanded(
                child: ListView(
                  children: [
                    for (var index = 0; index < anchors.length; index++)
                      ARProjectedAnchorTile(
                        key: ValueKey(
                          'ar_anchor_sheet_tile_${anchors[index].memory.id}',
                        ),
                        anchor: anchors[index],
                        isFocused: anchors[index].memory.id == focusedMemoryId,
                        stopNumber: isWallTrail ? index + 1 : null,
                        onFocus: () => onFocusAnchor(anchors[index]),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One row of [ARAnchorSheet]: where the anchor is, how trustworthy its
/// placement is, and what to do next (focus it, or calibrate it first).
class ARProjectedAnchorTile extends StatelessWidget {
  const ARProjectedAnchorTile({
    super.key,
    required this.anchor,
    required this.isFocused,
    required this.stopNumber,
    required this.onFocus,
  });

  final ARMemoryProjection anchor;
  final bool isFocused;

  /// 1-based position in a wall trail, or null outside a trail.
  final int? stopNumber;
  final VoidCallback onFocus;

  @override
  Widget build(BuildContext context) {
    final projection = anchor.projection;
    final memory = anchor.memory;
    final qualityColor = memory.needsCalibrationReview
        ? Colors.redAccent.shade100
        : arPlacementQualityColor(projection.quality);
    final stabilityLabel = memory.anchorHealthLabel;
    final stopNumber = this.stopNumber;

    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: onFocus,
      leading: stopNumber == null
          ? Icon(
              projection.isVisible
                  ? Icons.center_focus_strong
                  : Icons.navigation,
              color: projection.isVisible ? qualityColor : Colors.white54,
            )
          : CircleAvatar(
              key: ValueKey('ar_trail_stop_marker_${memory.id}'),
              radius: 15,
              backgroundColor:
                  isFocused ? Colors.cyanAccent.shade100 : Colors.white12,
              child: Text(
                '$stopNumber',
                style: TextStyle(
                  color: isFocused ? Colors.black87 : Colors.white,
                  fontSize: JzTypography.label,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
      title: Text(
        memory.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
      ),
      subtitle: Text(
        '${stopNumber == null ? '' : 'Stop $stopNumber • '}'
        '${projection.distanceLabel} • ${projection.directionLabel} • '
        '${projection.assessment.label} '
        '${(projection.confidenceScore * 100).round()}% • $stabilityLabel',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: Colors.white70),
      ),
      trailing: memory.needsCalibrationReview
          ? TextButton.icon(
              onPressed: () {
                Navigator.pushNamed(
                  context,
                  AppRoutes.memoryCalibration,
                  arguments: memory.id,
                );
              },
              icon: const Icon(Icons.tune, size: 18),
              label: const Text('Calibrate'),
              style: TextButton.styleFrom(
                foregroundColor: Colors.redAccent.shade100,
              ),
            )
          : isFocused
              ? Chip(
                  visualDensity: VisualDensity.compact,
                  avatar: const Icon(Icons.center_focus_strong, size: 16),
                  label: const Text('Focused'),
                  backgroundColor: Colors.cyanAccent.shade100,
                )
              : memory.isPrivate
                  ? const Icon(Icons.lock, color: Colors.orangeAccent, size: 18)
                  : null,
    );
  }
}
