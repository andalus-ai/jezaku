import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/models/home_filter.dart';

AnchorMemory _memory(
  String id, {
  bool isPrivate = false,
  bool hasArExperience = true,
  AnchorMediaAttachment? media,
  double gpsAccuracyMeters = 3,
}) {
  return AnchorMemory(
    id: id,
    title: id,
    caption: '',
    distanceLabel: '5 m',
    capturedAgo: 'Just now',
    locationLabel: '-6.9, 107.6',
    latitude: -6.9,
    longitude: 107.6,
    reactions: 0,
    isPrivate: isPrivate,
    hasArExperience: hasArExperience,
    mediaAttachment: media,
    captureMetadata: AnchorCaptureMetadata(
      altitudeMeters: 700,
      headingDegrees: 90,
      pitchDegrees: 0,
      rollDegrees: 0,
      gpsAccuracyMeters: gpsAccuracyMeters,
      anchorType: 'Hybrid geo/orientation',
      captureSource: 'GPS + compass + gyro',
    ),
  );
}

List<String> _ids(List<AnchorMemory> memories) =>
    [for (final memory in memories) memory.id];

void main() {
  final everything = [
    _memory('plain'),
    _memory('private', isPrivate: true),
    _memory('flat', hasArExperience: false),
    _memory(
      'photo',
      media: const AnchorMediaAttachment(type: AnchorMediaType.cameraPhoto),
    ),
    _memory('drifting', gpsAccuracyMeters: 20),
  ];
  const onWall = {'flat', 'photo'};

  group('HomeFilter.apply', () {
    test('nearby keeps everything, in order', () {
      expect(
        _ids(HomeFilter.nearby.apply(everything, onWall)),
        ['plain', 'private', 'flat', 'photo', 'drifting'],
      );
    });

    test('ar keeps frames with an AR experience', () {
      expect(
        _ids(HomeFilter.ar.apply(everything, onWall)),
        ['plain', 'private', 'photo', 'drifting'],
      );
    });

    test('media keeps frames with an attachment', () {
      expect(_ids(HomeFilter.media.apply(everything, onWall)), ['photo']);
    });

    test('private keeps private frames', () {
      expect(_ids(HomeFilter.private.apply(everything, onWall)), ['private']);
    });

    test('walls keeps frames linked to a virtual wall', () {
      expect(
        _ids(HomeFilter.walls.apply(everything, onWall)),
        ['flat', 'photo'],
      );
      expect(HomeFilter.walls.apply(everything, const {}), isEmpty);
    });

    test('needsCalibration keeps frames whose placement drifted', () {
      expect(
        _ids(HomeFilter.needsCalibration.apply(everything, onWall)),
        ['drifting'],
      );
    });

    test('every filter handles an empty list', () {
      for (final filter in HomeFilter.values) {
        expect(filter.apply(const [], const {}), isEmpty, reason: '$filter');
      }
    });
  });
}
