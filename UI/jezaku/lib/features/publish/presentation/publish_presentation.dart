import 'package:material_ui/material_ui.dart';
import 'package:jejaku/features/camera/models/capture_sensor_snapshot.dart';
import 'package:jejaku/features/camera/services/capture_fix_improvement.dart';
import 'package:jejaku/features/camera/states/capture_session_provider.dart';

/// What the primary button of the publish screen does right now.
///
/// A capture that needs calibration, or a recording with a low frame rate,
/// must be reviewed once before it can be published; after the person accepts
/// the review the button publishes ("Publish Anyway").
enum PublishAction {
  reviewPlacement('Review Placement'),
  reviewRecording('Review Recording'),
  publishAnyway('Publish Anyway'),
  publish('Publish');

  const PublishAction(this.label);

  final String label;

  /// True while the button only opens a review instead of publishing.
  bool get isReview =>
      this == PublishAction.reviewPlacement ||
      this == PublishAction.reviewRecording;

  IconData get icon => isReview ? Icons.warning_amber : Icons.cloud_upload;
}

/// The action for a capture with [snapshot] and an optional recording quality
/// warning, given which reviews the person already accepted.
PublishAction publishActionFor({
  required CaptureSensorSnapshot snapshot,
  required bool hasRecordingQualityWarning,
  required bool acceptedPlacementReview,
  required bool acceptedRecordingQualityReview,
}) {
  final needsPlacementCalibration =
      snapshot.captureReadinessLevel == CaptureReadinessLevel.calibrate;
  if (needsPlacementCalibration && !acceptedPlacementReview) {
    return PublishAction.reviewPlacement;
  }
  if (hasRecordingQualityWarning && !acceptedRecordingQualityReview) {
    return PublishAction.reviewRecording;
  }
  if (needsPlacementCalibration || hasRecordingQualityWarning) {
    return PublishAction.publishAnyway;
  }
  return PublishAction.publish;
}

/// Whether "Improve GPS" is offered: only while the fix is weaker than 8 m,
/// the point from which a capture needs calibration.
bool canImproveGpsFix(CaptureSensorSnapshot snapshot) {
  return snapshot.gpsAccuracyMeters > 8;
}

/// Snackbar text for the result of "Improve GPS", which re-reads the device
/// location; [accuracyMeters] is the stored accuracy after the attempt.
String fixImprovementMessage(
  FixImprovementOutcome outcome, {
  required double accuracyMeters,
}) {
  return switch (outcome) {
    FixImprovementOutcome.improved =>
      'Location fix improved to +/- ${accuracyMeters.toStringAsFixed(1)} m.',
    FixImprovementOutcome.notBetter =>
      'No better fix yet. Move near open sky and try again.',
    FixImprovementOutcome.movedAway =>
      'You have moved since the capture, so the new fix was not used.',
    FixImprovementOutcome.unavailable =>
      'Could not read the GPS. Check that location is turned on.',
    FixImprovementOutcome.noReference =>
      'This capture has no device location to improve. Retake it.',
  };
}

/// Snackbar text when the person tries to publish before reviewing placement.
String placementReviewMessage(CaptureSensorSnapshot snapshot) {
  return 'Review capture placement before publishing. '
      '${snapshot.captureGuidanceLabel}';
}

/// Snackbar text when the person tries to publish a low-quality recording
/// before reviewing it.
String recordingQualityReviewMessage(CaptureRecordingDraft? draft) {
  if (draft == null) {
    return 'Review recording quality before publishing.';
  }
  return 'Review recording quality before publishing. '
      '${draft.recordingQualityDetailLabel}';
}

/// Snackbar text after a memory was queued for upload.
String publishQueuedMessage({required int linkedWallCount}) {
  if (linkedWallCount == 0) {
    return 'Memory queued for upload.';
  }
  return 'Memory queued and linked to $linkedWallCount '
      'wall${linkedWallCount == 1 ? '' : 's'}.';
}

/// The recording health line of the preview: accepted quality, or the draft's
/// own status.
String recordingHealthLabel(
  CaptureRecordingDraft draft, {
  required bool qualityReviewAccepted,
}) {
  return draft.recordingQualityWarningLabel != null && qualityReviewAccepted
      ? 'Recording quality accepted'
      : draft.recordingHealthStatusLabel;
}

/// Whether the recording still needs its quality warning reviewed.
bool recordingNeedsQualityReview(
  CaptureRecordingDraft draft, {
  required bool qualityReviewAccepted,
}) {
  return draft.recordingQualityWarningLabel != null && !qualityReviewAccepted;
}
