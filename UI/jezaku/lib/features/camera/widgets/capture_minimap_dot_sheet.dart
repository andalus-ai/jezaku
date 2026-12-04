import 'package:jejaku/app/navigation/app_routes.dart';
import 'package:jejaku/features/camera/models/capture_minimap_dot.dart';
import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing;

/// Opens the detail sheet of one minimap dot: what it is, how far and which
/// way to turn from [headingDegrees], its walls, and shortcuts to the memory's
/// details and AR view.
void showMinimapDotPreview(
  BuildContext context, {
  required CaptureMinimapDot dot,
  required List<String> wallTitles,
  required double headingDegrees,
}) {
  final turnLabel = dot.turnLabelFrom(headingDegrees);

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) {
      final colorScheme = Theme.of(sheetContext).colorScheme;

      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    dot.hasRecordingQualityIssue
                        ? Icons.warning_amber_rounded
                        : dot.needsCalibrationReview
                            ? Icons.warning_amber
                            : dot.isPrivate
                                ? Icons.lock_outline
                                : Icons.photo_outlined,
                    color: dot.hasRecordingQualityIssue ||
                            dot.needsCalibrationReview
                        ? colorScheme.error
                        : colorScheme.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      dot.title,
                      style: Theme.of(sheetContext).textTheme.titleLarge,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: JzSpacing.sm),
              Text(
                dot.caption,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: JzSpacing.md),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  Chip(
                    avatar: const Icon(Icons.near_me_outlined, size: 18),
                    label: Text(dot.distanceLabel),
                  ),
                  Chip(
                    avatar: const Icon(Icons.explore_outlined, size: 18),
                    label: Text(dot.bearingLabel),
                  ),
                  Chip(
                    avatar: const Icon(
                      Icons.screen_rotation_alt_outlined,
                      size: 18,
                    ),
                    label: Text(turnLabel),
                  ),
                  Chip(
                    avatar: Icon(
                      dot.isPrivate ? Icons.lock_outline : Icons.public,
                      size: 18,
                    ),
                    label: Text(dot.isPrivate ? 'Private' : 'Public'),
                  ),
                  Chip(
                    avatar: const Icon(Icons.gps_fixed, size: 18),
                    label: Text(dot.anchorHealthLabel),
                  ),
                  if (dot.mediaTypeLabel != null)
                    Chip(
                      avatar: const Icon(Icons.perm_media_outlined, size: 18),
                      label: Text(dot.mediaTypeLabel!),
                    ),
                  if (dot.recordingQualitySummaryLabel != null)
                    Chip(
                      avatar: const Icon(
                        Icons.warning_amber_rounded,
                        size: 18,
                      ),
                      label: Text(dot.recordingQualitySummaryLabel!),
                    ),
                  Chip(
                    avatar: const Icon(Icons.location_on_outlined, size: 18),
                    label: Text(dot.locationLabel),
                  ),
                  for (final wallTitle in wallTitles)
                    Chip(
                      avatar: const Icon(Icons.grid_view, size: 18),
                      label: Text(wallTitle),
                    ),
                ],
              ),
              const SizedBox(height: JzSpacing.lg),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        Navigator.pushNamed(
                          context,
                          AppRoutes.memoryDetails,
                          arguments: dot.memoryId,
                        );
                      },
                      icon: const Icon(Icons.info_outline),
                      label: const Text('Open details'),
                    ),
                  ),
                  if (dot.hasArExperience) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.tonalIcon(
                        onPressed: () {
                          Navigator.of(sheetContext).pop();
                          Navigator.pushNamed(
                            context,
                            AppRoutes.arViewer,
                            arguments: dot.memoryId,
                          );
                        },
                        icon: const Icon(Icons.view_in_ar),
                        label: const Text('View AR'),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}
