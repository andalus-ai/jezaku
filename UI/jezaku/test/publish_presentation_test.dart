import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/camera/models/capture_sensor_snapshot.dart';
import 'package:jejaku/features/camera/services/capture_fix_improvement.dart';
import 'package:jejaku/features/camera/states/capture_session_provider.dart';
import 'package:jejaku/features/publish/presentation/publish_presentation.dart';

void main() {
  const steady = CaptureSensorSnapshot(
    latitude: -6.9175,
    longitude: 107.6191,
    altitudeMeters: 714.2,
    headingDegrees: 245,
    pitchDegrees: 0,
    rollDegrees: 0,
    gpsAccuracyMeters: 2,
    anchorType: 'Hybrid geo/orientation',
    captureSource: 'GPS + compass + gyro',
  );
  const weakGps = CaptureSensorSnapshot(
    latitude: -6.9175,
    longitude: 107.6191,
    altitudeMeters: 714.2,
    headingDegrees: 245,
    pitchDegrees: 0,
    rollDegrees: 0,
    gpsAccuracyMeters: 12.4,
    anchorType: 'Hybrid geo/orientation',
    captureSource: 'GPS + compass + gyro',
  );
  const lowFpsRecording = CaptureRecordingDraft(
    filePath: '/tmp/recording.mp4',
    duration: Duration(seconds: 10),
    frameCount: 100,
    targetFps: 30,
  );
  const healthyRecording = CaptureRecordingDraft(
    filePath: '/tmp/recording.mp4',
    duration: Duration(seconds: 10),
    frameCount: 300,
    targetFps: 30,
  );

  PublishAction actionFor(
    CaptureSensorSnapshot snapshot, {
    bool recordingWarning = false,
    bool placementAccepted = false,
    bool recordingAccepted = false,
  }) {
    return publishActionFor(
      snapshot: snapshot,
      hasRecordingQualityWarning: recordingWarning,
      acceptedPlacementReview: placementAccepted,
      acceptedRecordingQualityReview: recordingAccepted,
    );
  }

  group('publishActionFor', () {
    test('publishes a well-placed capture straight away', () {
      expect(steady.captureReadinessLevel, isNot(CaptureReadinessLevel.calibrate));
      expect(actionFor(steady), PublishAction.publish);
    });

    test('asks to review placement first, even with a recording warning', () {
      expect(weakGps.captureReadinessLevel, CaptureReadinessLevel.calibrate);
      expect(actionFor(weakGps), PublishAction.reviewPlacement);
      expect(
        actionFor(weakGps, recordingWarning: true),
        PublishAction.reviewPlacement,
      );
    });

    test('asks to review the recording once placement is fine or accepted', () {
      expect(
        actionFor(steady, recordingWarning: true),
        PublishAction.reviewRecording,
      );
      expect(
        actionFor(weakGps, recordingWarning: true, placementAccepted: true),
        PublishAction.reviewRecording,
      );
    });

    test('publishes anyway once every review was accepted', () {
      expect(
        actionFor(weakGps, placementAccepted: true),
        PublishAction.publishAnyway,
      );
      expect(
        actionFor(steady, recordingWarning: true, recordingAccepted: true),
        PublishAction.publishAnyway,
      );
      expect(
        actionFor(
          weakGps,
          recordingWarning: true,
          placementAccepted: true,
          recordingAccepted: true,
        ),
        PublishAction.publishAnyway,
      );
    });

    test('a recording review alone does not clear the placement review', () {
      expect(
        actionFor(weakGps, recordingWarning: true, recordingAccepted: true),
        PublishAction.reviewPlacement,
      );
    });
  });

  group('PublishAction', () {
    test('labels the button', () {
      expect(PublishAction.reviewPlacement.label, 'Review Placement');
      expect(PublishAction.reviewRecording.label, 'Review Recording');
      expect(PublishAction.publishAnyway.label, 'Publish Anyway');
      expect(PublishAction.publish.label, 'Publish');
    });

    test('shows a warning only while a review is pending', () {
      expect(PublishAction.reviewPlacement.isReview, isTrue);
      expect(PublishAction.reviewRecording.isReview, isTrue);
      expect(PublishAction.publishAnyway.isReview, isFalse);
      expect(PublishAction.publish.isReview, isFalse);
      expect(PublishAction.reviewPlacement.icon, Icons.warning_amber);
      expect(PublishAction.publishAnyway.icon, Icons.cloud_upload);
      expect(PublishAction.publish.icon, Icons.cloud_upload);
    });
  });

  group('GPS improvement', () {
    test('is offered only above 8 m', () {
      expect(canImproveGpsFix(weakGps), isTrue);
      expect(canImproveGpsFix(weakGps.copyWith(gpsAccuracyMeters: 8)), isFalse);
      expect(canImproveGpsFix(steady), isFalse);
    });

    test('reports each outcome of a re-read', () {
      expect(
        fixImprovementMessage(
          FixImprovementOutcome.improved,
          accuracyMeters: 4.25,
        ),
        'Location fix improved to +/- 4.3 m.',
      );
      expect(
        fixImprovementMessage(
          FixImprovementOutcome.notBetter,
          accuracyMeters: 12,
        ),
        'No better fix yet. Move near open sky and try again.',
      );
      expect(
        fixImprovementMessage(
          FixImprovementOutcome.movedAway,
          accuracyMeters: 12,
        ),
        'You have moved since the capture, so the new fix was not used.',
      );
      expect(
        fixImprovementMessage(
          FixImprovementOutcome.unavailable,
          accuracyMeters: 12,
        ),
        'Could not read the GPS. Check that location is turned on.',
      );
      expect(
        fixImprovementMessage(
          FixImprovementOutcome.noReference,
          accuracyMeters: 12,
        ),
        'This capture has no device location to improve. Retake it.',
      );
    });
  });

  group('messages', () {
    test('placement review carries the capture guidance', () {
      expect(
        placementReviewMessage(weakGps),
        'Review capture placement before publishing. '
        'Move near open sky for better GPS.',
      );
    });

    test('recording review carries the quality detail when there is a draft',
        () {
      expect(
        recordingQualityReviewMessage(lowFpsRecording),
        'Review recording quality before publishing. '
        'Captured 10.0 of 30 fps target',
      );
      expect(
        recordingQualityReviewMessage(null),
        'Review recording quality before publishing.',
      );
    });

    test('queued message counts linked walls', () {
      expect(
        publishQueuedMessage(linkedWallCount: 0),
        'Memory queued for upload.',
      );
      expect(
        publishQueuedMessage(linkedWallCount: 1),
        'Memory queued and linked to 1 wall.',
      );
      expect(
        publishQueuedMessage(linkedWallCount: 3),
        'Memory queued and linked to 3 walls.',
      );
    });
  });

  group('recording health', () {
    test('flags a low frame rate until the review is accepted', () {
      expect(
        recordingNeedsQualityReview(
          lowFpsRecording,
          qualityReviewAccepted: false,
        ),
        isTrue,
      );
      expect(
        recordingHealthLabel(lowFpsRecording, qualityReviewAccepted: false),
        'Needs quality review',
      );
      expect(
        recordingNeedsQualityReview(
          lowFpsRecording,
          qualityReviewAccepted: true,
        ),
        isFalse,
      );
      expect(
        recordingHealthLabel(lowFpsRecording, qualityReviewAccepted: true),
        'Recording quality accepted',
      );
    });

    test('a healthy recording is ready to publish either way', () {
      for (final accepted in [false, true]) {
        expect(
          recordingNeedsQualityReview(
            healthyRecording,
            qualityReviewAccepted: accepted,
          ),
          isFalse,
        );
        expect(
          recordingHealthLabel(
            healthyRecording,
            qualityReviewAccepted: accepted,
          ),
          'Ready to publish',
        );
      }
    });
  });
}
