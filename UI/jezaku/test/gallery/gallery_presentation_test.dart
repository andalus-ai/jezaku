import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/gallery/presentation/gallery_presentation.dart';
import 'package:jejaku/features/home/models/anchor_map_point.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/services/viewer_location.dart';
import 'package:jejaku/features/trails/models/ar_trail_session.dart';

AnchorMemory _memory(
  String id, {
  bool isPrivate = false,
  bool hasArExperience = true,
  int reactions = 0,
  String distanceLabel = '10 m',
  double latitude = -6.9175,
  double gpsAccuracyMeters = 3.2,
  AnchorMediaAttachment? media,
}) {
  return AnchorMemory(
    id: id,
    title: 'Memory $id',
    caption: 'Caption $id',
    distanceLabel: distanceLabel,
    capturedAgo: 'Just now',
    locationLabel: '$latitude, 107.6191',
    latitude: latitude,
    longitude: 107.6191,
    reactions: reactions,
    isPrivate: isPrivate,
    hasArExperience: hasArExperience,
    mediaAttachment: media,
    captureMetadata: AnchorCaptureMetadata(
      altitudeMeters: 714.2,
      headingDegrees: 245,
      pitchDegrees: -2,
      rollDegrees: 0.4,
      gpsAccuracyMeters: gpsAccuracyMeters,
      anchorType: 'Hybrid geo/orientation',
      captureSource: 'GPS + compass + gyro',
    ),
  );
}

List<String> _ids(List<AnchorMemory> memories) =>
    [for (final memory in memories) memory.id];

List<AnchorMemory> _items(
  List<AnchorMemory> anchors, {
  GalleryView view = GalleryView.all,
  GalleryMediaFilter mediaFilter = GalleryMediaFilter.all,
  GallerySortOption sort = GallerySortOption.newest,
  ViewerLocation origin = ViewerLocation.fallback,
}) {
  return galleryItemsFor(
    anchors: anchors,
    view: view,
    mediaFilter: mediaFilter,
    sort: sort,
    origin: origin,
  );
}

const _photo = AnchorMediaAttachment(type: AnchorMediaType.cameraPhoto);
const _imported = AnchorMediaAttachment(type: AnchorMediaType.importedPhoto);
const _snapshot = AnchorMediaAttachment(type: AnchorMediaType.arSnapshot);
const _slowRecording = AnchorMediaAttachment(
  type: AnchorMediaType.arRecording,
  duration: Duration(seconds: 1),
  frameCount: 3,
  targetFps: 30,
);
const _smoothRecording = AnchorMediaAttachment(
  type: AnchorMediaType.arRecording,
  duration: Duration(seconds: 1),
  frameCount: 30,
  targetFps: 30,
);

void main() {
  group('galleryItemsFor views', () {
    final anchors = [
      _memory('a'),
      _memory('b', isPrivate: true, hasArExperience: false),
      _memory('c', hasArExperience: false),
    ];

    test('all keeps every memory in the given order', () {
      expect(_ids(_items(anchors)), ['a', 'b', 'c']);
    });

    test('private keeps only private memories', () {
      expect(_ids(_items(anchors, view: GalleryView.private)), ['b']);
    });

    test('AR keeps only memories with an AR experience', () {
      expect(_ids(_items(anchors, view: GalleryView.ar)), ['a']);
    });

    test('review keeps the memories that need calibration review', () {
      final withIssues = [
        _memory('ok'),
        _memory('poor', gpsAccuracyMeters: 120),
      ];

      expect(
        _ids(_items(withIssues, view: GalleryView.review)),
        _ids([
          for (final m in withIssues)
            if (m.needsCalibrationReview) m,
        ]),
      );
    });

    test('never changes the list it is given', () {
      final input = [_memory('a', reactions: 1), _memory('b', reactions: 5)];
      _items(input, sort: GallerySortOption.reactions);
      _items(input, sort: GallerySortOption.oldest);

      expect(_ids(input), ['a', 'b']);
    });
  });

  group('galleryItemsFor media view', () {
    final anchors = [
      _memory('none'),
      _memory('photo', media: _photo),
      _memory('imported', media: _imported),
      _memory('snapshot', media: _snapshot),
      _memory('slow', media: _slowRecording),
      _memory('smooth', media: _smoothRecording),
    ];

    List<String> media(GalleryMediaFilter filter) => _ids(
          _items(
            anchors,
            view: GalleryView.media,
            mediaFilter: filter,
          ),
        );

    test('all media drops memories without an attachment', () {
      expect(media(GalleryMediaFilter.all), [
        'photo',
        'imported',
        'snapshot',
        'slow',
        'smooth',
      ]);
    });

    test('photos are camera and imported photos', () {
      expect(media(GalleryMediaFilter.photos), ['photo', 'imported']);
    });

    test('AR snapshots and recordings are told apart', () {
      expect(media(GalleryMediaFilter.arSnapshots), ['snapshot']);
      expect(media(GalleryMediaFilter.arRecordings), ['slow', 'smooth']);
    });

    test('quality issues keep recordings with a quality warning', () {
      expect(media(GalleryMediaFilter.qualityIssues), ['slow']);
    });

    test('the media filter is ignored outside the media view', () {
      expect(
        _ids(_items(anchors, mediaFilter: GalleryMediaFilter.photos)).length,
        anchors.length,
      );
    });
  });

  group('galleryItemsFor sorting', () {
    test('oldest reverses the newest-first order', () {
      final anchors = [_memory('a'), _memory('b'), _memory('c')];

      expect(
        _ids(_items(anchors, sort: GallerySortOption.oldest)),
        ['c', 'b', 'a'],
      );
    });

    test('most reactions first', () {
      final anchors = [
        _memory('a', reactions: 1),
        _memory('b', reactions: 9),
        _memory('c', reactions: 4),
      ];

      expect(
        _ids(_items(anchors, sort: GallerySortOption.reactions)),
        ['b', 'c', 'a'],
      );
    });

    test('nearest uses the distance label while the location is not live', () {
      final anchors = [
        _memory('far', distanceLabel: '80 m'),
        _memory('near', distanceLabel: '5 m'),
        _memory('mid', distanceLabel: '30 m'),
      ];

      expect(
        _ids(_items(anchors, sort: GallerySortOption.nearest)),
        ['near', 'mid', 'far'],
      );
    });

    test('nearest uses coordinates while the location is live', () {
      const origin = ViewerLocation(
        latitude: 0,
        longitude: 107.6191,
        isLive: true,
      );
      final anchors = [
        _memory('far', latitude: 0.001, distanceLabel: '1 m'),
        _memory('near', latitude: 0.0001, distanceLabel: '90 m'),
      ];

      expect(
        _ids(_items(anchors, sort: GallerySortOption.nearest, origin: origin)),
        ['near', 'far'],
      );
    });
  });

  group('galleryDistanceMeters', () {
    test('reads the label while the location is not live', () {
      expect(
        galleryDistanceMeters(
          _memory('a', distanceLabel: '7 m'),
          ViewerLocation.fallback,
        ),
        7,
      );
    });
  });

  group('galleryCountLabel', () {
    String label(
      int count,
      GalleryView view, [
      GalleryMediaFilter filter = GalleryMediaFilter.all,
    ]) {
      return galleryCountLabel(count: count, view: view, mediaFilter: filter);
    }

    test('words the count for each view', () {
      expect(label(3, GalleryView.all), '3 memories');
      expect(label(1, GalleryView.all), '1 memory');
      expect(label(2, GalleryView.ar), '2 AR memories');
      expect(label(1, GalleryView.private), '1 private memory');
      expect(label(0, GalleryView.review), '0 review memories');
    });

    test('names the media filter in the media view', () {
      expect(
        label(2, GalleryView.media, GalleryMediaFilter.photos),
        '2 photo memories',
      );
      expect(
        label(1, GalleryView.media, GalleryMediaFilter.qualityIssues),
        '1 quality issue memory',
      );
    });
  });

  test('the sort confirmation names the order', () {
    expect(
      gallerySortedMessage(GallerySortOption.reactions),
      'Gallery sorted by most reactions.',
    );
  });

  group('galleryTrailSessionFor', () {
    AnchorMapPoint point(String id) {
      return AnchorMapPoint(
        memory: _memory(id),
        distanceMeters: 5,
        bearingDegrees: 0,
        directionLabel: 'N',
        radiusFraction: 0.1,
        eastFraction: 0,
        northFraction: 0.1,
      );
    }

    test('has no session without points', () {
      expect(galleryTrailSessionFor(const []), isNull);
    });

    test('walks the points in order as a gallery trail', () {
      final session = galleryTrailSessionFor([point('a'), point('b')]);

      expect(session?.memoryIds, ['a', 'b']);
      expect(session?.title, 'Gallery spatial trail');
      expect(session?.source, ARTrailSource.gallery);
    });
  });
}
