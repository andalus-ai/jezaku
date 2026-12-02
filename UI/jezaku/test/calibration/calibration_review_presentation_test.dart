import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/calibration/presentation/calibration_review_presentation.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';

void main() {
  // GPS and compass drift: two issues.
  final gpsAndCompass = _memory('a', gpsAccuracy: 12, heading: double.nan);
  // Tilt only: one issue.
  final tiltOnly = _memory('b', pitch: 15);
  // GPS only: one issue.
  final gpsOnly = _memory('c', gpsAccuracy: 9);
  final aligned = _memory('d');
  final queue = [gpsAndCompass, tiltOnly, gpsOnly];

  group('CalibrationReviewFilter.matches', () {
    test('each filter picks the anchors with that drift', () {
      expect(CalibrationReviewFilter.all.matches(aligned), isTrue);
      expect(CalibrationReviewFilter.gps.matches(gpsAndCompass), isTrue);
      expect(CalibrationReviewFilter.gps.matches(tiltOnly), isFalse);
      expect(CalibrationReviewFilter.compass.matches(gpsAndCompass), isTrue);
      expect(CalibrationReviewFilter.compass.matches(gpsOnly), isFalse);
      expect(CalibrationReviewFilter.tilt.matches(tiltOnly), isTrue);
      expect(CalibrationReviewFilter.tilt.matches(gpsAndCompass), isFalse);
    });

    test('counts per filter', () {
      expect(calibrationIssueCountFor(queue, CalibrationReviewFilter.all), 3);
      expect(calibrationIssueCountFor(queue, CalibrationReviewFilter.gps), 2);
      expect(
        calibrationIssueCountFor(queue, CalibrationReviewFilter.compass),
        1,
      );
      expect(calibrationIssueCountFor(queue, CalibrationReviewFilter.tilt), 1);
      expect(
        calibrationIssueCountFor(const [], CalibrationReviewFilter.gps),
        0,
      );
    });
  });

  group('CalibrationReviewFilter labels', () {
    test('chip labels carry the count', () {
      expect(CalibrationReviewFilter.all.label(3), 'All 3');
      expect(CalibrationReviewFilter.gps.label(2), 'GPS 2');
      expect(CalibrationReviewFilter.compass.label(0), 'Compass 0');
      expect(CalibrationReviewFilter.tilt.label(1), 'Tilt 1');
    });

    test('apply labels pluralise and name the filter', () {
      expect(CalibrationReviewFilter.all.applyLabel(0), 'No suggestions');
      expect(CalibrationReviewFilter.gps.applyLabel(0), 'No GPS suggestions');
      expect(
        CalibrationReviewFilter.compass.applyLabel(0),
        'No compass suggestions',
      );
      expect(CalibrationReviewFilter.tilt.applyLabel(0), 'No tilt suggestions');
      expect(CalibrationReviewFilter.all.applyLabel(1), 'Apply 1 suggestion');
      expect(CalibrationReviewFilter.all.applyLabel(4), 'Apply 4 suggestions');
      expect(
        CalibrationReviewFilter.gps.applyLabel(2),
        'Apply 2 GPS suggestions',
      );
      expect(
        CalibrationReviewFilter.compass.applyLabel(1),
        'Apply 1 compass suggestion',
      );
      expect(
        CalibrationReviewFilter.tilt.applyLabel(3),
        'Apply 3 tilt suggestions',
      );
    });

    test('every filter has an empty state and an icon', () {
      for (final filter in CalibrationReviewFilter.values) {
        expect(filter.emptyTitle, isNotEmpty);
        expect(filter.emptyDescription, isNotEmpty);
      }
      expect(CalibrationReviewFilter.all.emptyTitle,
          'No anchors need calibration');
      expect(CalibrationReviewFilter.gps.icon, Icons.gps_fixed);
    });
  });

  group('queue summary', () {
    test('sums the placement issues of every anchor', () {
      expect(totalCalibrationIssueCount(queue), 4);
      expect(totalCalibrationIssueCount(const []), 0);
    });

    test('names the most common issue, preferring GPS then compass', () {
      expect(mostCommonCalibrationIssueLabel(queue), 'GPS drift high');
      expect(
        mostCommonCalibrationIssueLabel([gpsAndCompass, tiltOnly]),
        'GPS drift high',
      );
      expect(
        mostCommonCalibrationIssueLabel([
          _memory('x', heading: double.nan),
          _memory('y', heading: double.nan),
          tiltOnly,
        ]),
        'Compass unavailable',
      );
      expect(
        mostCommonCalibrationIssueLabel([
          tiltOnly,
          _memory('z', pitch: 20),
          gpsOnly,
        ]),
        'High tilt',
      );
    });

    test('pluralises the summary chips', () {
      expect(anchorsWaitingLabel(1), '1 anchor waiting');
      expect(anchorsWaitingLabel(3), '3 anchors waiting');
      expect(totalPlacementIssuesLabel(1), '1 total placement issue');
      expect(totalPlacementIssuesLabel(4), '4 total placement issues');
    });
  });

  group('snackbar messages', () {
    test('say how many corrections were applied or restored', () {
      expect(suggestionsAppliedMessage(1), 'Applied 1 suggested correction.');
      expect(suggestionsAppliedMessage(3), 'Applied 3 suggested corrections.');
      expect(calibrationsRestoredMessage(1), 'Restored 1 calibration anchor.');
      expect(
        calibrationsRestoredMessage(3),
        'Restored 3 calibration anchors.',
      );
    });
  });
}

AnchorMemory _memory(
  String id, {
  double gpsAccuracy = 3.2,
  double heading = 245,
  double pitch = 0,
  double roll = 0,
}) {
  return AnchorMemory(
    id: id,
    title: 'Memory $id',
    caption: 'Caption $id',
    distanceLabel: '7 m',
    capturedAgo: 'Just now',
    locationLabel: '-6.9175, 107.6191',
    latitude: -6.9175,
    longitude: 107.6191,
    reactions: 0,
    captureMetadata: AnchorCaptureMetadata(
      altitudeMeters: 714.2,
      headingDegrees: heading,
      pitchDegrees: pitch,
      rollDegrees: roll,
      gpsAccuracyMeters: gpsAccuracy,
      anchorType: 'Hybrid geo/orientation',
      captureSource: 'GPS + compass + gyro',
    ),
  );
}
