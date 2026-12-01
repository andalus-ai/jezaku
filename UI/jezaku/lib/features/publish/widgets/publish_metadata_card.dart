import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing;
import 'package:jejaku/features/camera/models/capture_sensor_snapshot.dart';
import 'package:jejaku/features/camera/states/capture_session_provider.dart';
import 'package:jejaku/features/publish/widgets/placement_confidence_panel.dart';
import 'package:jejaku/features/publish/widgets/publish_metadata_row.dart';
import 'package:jejaku/features/publish/widgets/publish_review_panels.dart';

/// The "Capture Metadata" card of the publish screen: placement confidence,
/// the sensor readings, the review panels that block publishing until the
/// person accepts them, and the GPS accuracy slider.
class PublishMetadataCard extends StatelessWidget {
  const PublishMetadataCard({
    super.key,
    required this.captureSession,
    required this.snapshot,
    required this.radiusMeters,
    required this.gpsAccuracyMeters,
    required this.acceptedPlacementReview,
    required this.acceptedRecordingQualityReview,
    required this.onGpsAccuracyChanged,
    required this.onImproveFix,
    required this.onAcceptPlacementReview,
    required this.onAcceptRecordingQualityReview,
  });

  final CaptureSessionState captureSession;

  /// The session's active snapshot with the GPS accuracy the person chose.
  final CaptureSensorSnapshot snapshot;
  final double radiusMeters;
  final double gpsAccuracyMeters;
  final bool acceptedPlacementReview;
  final bool acceptedRecordingQualityReview;
  final ValueChanged<double> onGpsAccuracyChanged;
  final VoidCallback onImproveFix;
  final VoidCallback onAcceptPlacementReview;
  final VoidCallback onAcceptRecordingQualityReview;

  @override
  Widget build(BuildContext context) {
    final recordingDraft = captureSession.recordingDraft;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(JzSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Capture Metadata',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: JzSpacing.md),
            PlacementConfidencePanel(snapshot: snapshot),
            const SizedBox(height: JzSpacing.md),
            PublishMetadataRow(
              key: const ValueKey('capture_state_row'),
              icon: Icons.radio_button_checked,
              label: 'Capture State',
              value: captureSession.statusLabel,
            ),
            PublishMetadataRow(
              icon: Icons.view_in_ar,
              label: 'Anchor Plan',
              value:
                  '${captureSession.anchorPreset.label} - ${radiusMeters.round()} m',
            ),
            PublishMetadataRow(
              icon: Icons.schedule,
              label: 'Captured',
              value: captureSession.captureTimeLabel,
            ),
            PublishMetadataRow(
              icon: Icons.location_on_outlined,
              label: 'Location',
              value: snapshot.locationLabel,
            ),
            PublishMetadataRow(
              icon: Icons.height,
              label: 'Altitude',
              value: '${snapshot.altitudeMeters.toStringAsFixed(1)} m',
            ),
            PublishMetadataRow(
              icon: Icons.navigation,
              label: 'Heading',
              value: snapshot.headingLabel,
            ),
            PublishMetadataRow(
              icon: Icons.screen_rotation_alt,
              label: 'Pitch / Roll',
              value: snapshot.attitudeLabel,
            ),
            PublishMetadataRow(
              icon: Icons.sensors_outlined,
              label: 'Source',
              value: snapshot.captureSource,
            ),
            if (captureSession.localPose != null)
              PublishMetadataRow(
                icon: Icons.wallpaper,
                label: 'AR Surface',
                value: captureSession.localPose!.surfaceLabel,
              ),
            const SizedBox(height: JzSpacing.sm),
            Wrap(
              spacing: JzSpacing.sm,
              runSpacing: JzSpacing.sm,
              children: [
                Chip(
                  avatar: const Icon(Icons.gps_fixed, size: 18),
                  label: Text(snapshot.accuracyLabel),
                ),
                Chip(
                  avatar: const Icon(Icons.verified_outlined, size: 18),
                  label: Text(snapshot.qualityLabel),
                ),
              ],
            ),
            if (snapshot.captureReadinessLevel ==
                CaptureReadinessLevel.calibrate) ...[
              const SizedBox(height: JzSpacing.sm),
              PublishPlacementReviewPanel(
                snapshot: snapshot,
                accepted: acceptedPlacementReview,
                onImproveFix: onImproveFix,
                onUseAnyway: onAcceptPlacementReview,
              ),
            ],
            if (recordingDraft?.recordingQualityWarningLabel != null) ...[
              const SizedBox(height: JzSpacing.sm),
              PublishRecordingQualityReviewPanel(
                draft: recordingDraft!,
                accepted: acceptedRecordingQualityReview,
                onUseAnyway: onAcceptRecordingQualityReview,
              ),
            ],
            Slider(
              key: const ValueKey('gps_accuracy_slider'),
              min: 1,
              max: 15,
              divisions: 28,
              value: gpsAccuracyMeters,
              label: '+/- ${gpsAccuracyMeters.toStringAsFixed(1)} m',
              onChanged: onGpsAccuracyChanged,
            ),
          ],
        ),
      ),
    );
  }
}
