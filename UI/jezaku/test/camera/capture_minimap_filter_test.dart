import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/camera/models/capture_minimap_dot.dart';
import 'package:jejaku/features/camera/presentation/camera_presentation.dart';
import 'package:jejaku/features/camera/presentation/capture_minimap_filter.dart';

CaptureMinimapDot _dot(
  String id, {
  bool isPrivate = false,
  String? qualityWarning,
  double distance = 10,
  double bearing = 90,
}) {
  return CaptureMinimapDot(
    memoryId: id,
    title: 'Memory $id',
    caption: 'Caption $id',
    locationLabel: 'Place $id',
    anchorHealthLabel: 'Healthy',
    latitude: -6.9,
    longitude: 107.6,
    distanceMeters: distance,
    bearingDegrees: bearing,
    isPrivate: isPrivate,
    needsCalibrationReview: false,
    hasArExperience: true,
    hasMediaAttachment: false,
    recordingQualityWarningLabel: qualityWarning,
  );
}

void main() {
  group('CaptureMinimapFilter', () {
    final publicDot = _dot('public');
    final privateDot = _dot('private', isPrivate: true);
    final qualityDot = _dot('quality', qualityWarning: 'Shaky');
    const wallLinked = {'private'};

    test('every filter has its own chip label', () {
      expect(
        [for (final f in CaptureMinimapFilter.values) f.label],
        ['All', 'Private', 'Public', 'Walls', 'Quality'],
      );
    });

    test('all keeps every dot', () {
      for (final dot in [publicDot, privateDot, qualityDot]) {
        expect(CaptureMinimapFilter.all.matches(dot, wallLinked), isTrue);
      }
    });

    test('public and private split the dots by audience', () {
      expect(
        CaptureMinimapFilter.publicAnchors.matches(publicDot, wallLinked),
        isTrue,
      );
      expect(
        CaptureMinimapFilter.publicAnchors.matches(privateDot, wallLinked),
        isFalse,
      );
      expect(
        CaptureMinimapFilter.privateAnchors.matches(privateDot, wallLinked),
        isTrue,
      );
      expect(
        CaptureMinimapFilter.privateAnchors.matches(publicDot, wallLinked),
        isFalse,
      );
    });

    test('walls keeps only the memories shown on a wall', () {
      expect(
        CaptureMinimapFilter.wallLinked.matches(privateDot, wallLinked),
        isTrue,
      );
      expect(
        CaptureMinimapFilter.wallLinked.matches(publicDot, wallLinked),
        isFalse,
      );
      expect(
        CaptureMinimapFilter.wallLinked.matches(privateDot, const {}),
        isFalse,
      );
    });

    test('quality keeps only dots with a recording quality warning', () {
      expect(
        CaptureMinimapFilter.qualityIssues.matches(qualityDot, wallLinked),
        isTrue,
      );
      expect(
        CaptureMinimapFilter.qualityIssues.matches(publicDot, wallLinked),
        isFalse,
      );
    });

    test('count labels word the number for each filter', () {
      expect(CaptureMinimapFilter.all.countLabel(3), '3 in range');
      expect(CaptureMinimapFilter.publicAnchors.countLabel(2), '2 public');
      expect(CaptureMinimapFilter.privateAnchors.countLabel(1), '1 private');
      expect(CaptureMinimapFilter.wallLinked.countLabel(0), '0 with walls');
      expect(CaptureMinimapFilter.qualityIssues.countLabel(4), '4 quality');
    });
  });

  group('trailRoutePointsForDots', () {
    test('keeps the dots in order with their position and flags', () {
      final points = trailRoutePointsForDots([
        _dot('a', distance: 5, bearing: 10),
        _dot('b', isPrivate: true, distance: 20, bearing: 200),
      ]);

      expect(points.map((p) => p.memoryId), ['a', 'b']);
      expect(points.map((p) => p.title), ['Memory a', 'Memory b']);
      expect(points.map((p) => p.distanceFromOriginMeters), [5, 20]);
      expect(points.map((p) => p.bearingFromOriginDegrees), [10, 200]);
      expect(points.map((p) => p.isPrivate), [false, true]);
    });

    test('has no points for no dots', () {
      expect(trailRoutePointsForDots(const []), isEmpty);
    });
  });
}
