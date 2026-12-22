import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/models/frame_audience.dart';
import 'package:jejaku/features/sync/outbox/frame_publish_job_mapper.dart';
import 'package:jejaku/features/sync/outbox/frame_publisher.dart';

final _jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 0, 0x10]);
final _png = Uint8List.fromList(
  [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0],
);
final _webp = Uint8List.fromList(
  [0x52, 0x49, 0x46, 0x46, 1, 2, 3, 4, 0x57, 0x45, 0x42, 0x50],
);
final _heic = Uint8List.fromList(
  [0, 0, 0, 0x18, 0x66, 0x74, 0x79, 0x70, 0x68, 0x65, 0x69, 0x63],
);

AnchorMemory _memory({
  AnchorMediaAttachment? media,
  FrameAudience audience = FrameAudience.friends,
  double heading = 90,
  double pitch = 0,
  double roll = 0,
  double accuracy = 4,
  double? altitudeAccuracy,
  double? headingSpread,
  bool ar = true,
  String look = 'oak',
}) {
  return AnchorMemory(
    id: 'frame-1',
    title: 't',
    caption: 'Sunset wall',
    distanceLabel: '',
    capturedAgo: '',
    locationLabel: '',
    latitude: -6.9,
    longitude: 107.6,
    reactions: 0,
    captureMetadata: AnchorCaptureMetadata(
      altitudeMeters: 700,
      headingDegrees: heading,
      pitchDegrees: pitch,
      rollDegrees: roll,
      gpsAccuracyMeters: accuracy,
      altitudeAccuracyMeters: altitudeAccuracy,
      headingSpreadDegrees: headingSpread,
      anchorType: 'Wall anchor - 2 m plan',
      captureSource: 'GPS + compass',
    ),
    mediaAttachment: media,
    capturedAt: DateTime.utc(2026, 11, 26, 8),
    audience: audience,
    frameLookId: look,
    hasArExperience: ar,
  );
}

AnchorMediaAttachment _photo(Uint8List bytes) =>
    AnchorMediaAttachment(type: AnchorMediaType.cameraPhoto, bytes: bytes);

void main() {
  group('FramePublishJobMapper.fromMemory placement', () {
    test('a frame without a correction is sent where it was captured', () {
      final job = FramePublishJobMapper.fromMemory(
        _memory(media: _photo(_jpeg)),
        ownerId: 'u-1',
      );

      expect(job.latitude, -6.9);
      expect(job.longitude, 107.6);
      expect(job.altitudeMeters, 700);
    });

    test('a corrected frame is sent where the owner moved it to', () {
      final moved = _memory(media: _photo(_jpeg)).copyWith(
        captureMetadata: _memory().captureMetadata.copyWith(
              correctionEastMeters: 10,
              correctionNorthMeters: -20,
              correctionUpMeters: 1.5,
            ),
      );

      final job = FramePublishJobMapper.fromMemory(moved, ownerId: 'u-1');

      expect(job.latitude, closeTo(-6.9 - 20 / 111320, 1e-9));
      expect(job.longitude, greaterThan(107.6));
      expect(job.altitudeMeters, 701.5);
    });
  });

  group('FramePublishJobMapper.fromMemory accuracy', () {
    FramePublishJob jobOf({double? altitude, double? spread}) {
      return FramePublishJobMapper.fromMemory(
        _memory(
          media: _photo(_jpeg),
          altitudeAccuracy: altitude,
          headingSpread: spread,
        ),
        ownerId: 'u-1',
      );
    }

    test('carries the altitude accuracy and compass spread', () {
      final job = jobOf(altitude: 4.5, spread: 2.5);

      expect(job.altitudeAccuracyMeters, 4.5);
      expect(job.headingSpreadDegrees, 2.5);
    });

    test('leaves them unknown for a frame saved before they were measured', () {
      final job = jobOf();

      expect(job.altitudeAccuracyMeters, isNull);
      expect(job.headingSpreadDegrees, isNull);
    });

    test('leaves out values the service would refuse', () {
      expect(jobOf(altitude: 0).altitudeAccuracyMeters, isNull);
      expect(jobOf(altitude: 20000).altitudeAccuracyMeters, isNull);
      expect(jobOf(altitude: double.nan).altitudeAccuracyMeters, isNull);
      expect(jobOf(spread: -1).headingSpreadDegrees, isNull);
      expect(jobOf(spread: 400).headingSpreadDegrees, isNull);
      expect(jobOf(spread: 0).headingSpreadDegrees, 0);
    });
  });

  group('FramePublishJobMapper.fromMemory', () {
    test('carries the frame the way the memory service expects it', () {
      final job = FramePublishJobMapper.fromMemory(
        _memory(media: _photo(_jpeg)),
        ownerId: 'u-1',
      );

      expect(job.memoryId, 'frame-1');
      expect(job.ownerId, 'u-1');
      expect(job.visibility, 'friends');
      expect(job.frameStyle, 'oak');
      expect(job.caption, 'Sunset wall');
      expect(job.latitude, -6.9);
      expect(job.longitude, 107.6);
      expect(job.altitudeMeters, 700);
      expect(job.headingDegrees, 90);
      expect(job.gpsAccuracyMeters, 4);
      expect(job.capturedAt, DateTime.utc(2026, 11, 26, 8));
      expect(job.photo!.contentType, 'image/jpeg');
      expect(job.photo!.fileName, 'frame-1.jpg');
      expect(job.isPublic, isFalse);
    });

    test('the audience travels as the service names it', () {
      for (final audience in FrameAudience.values) {
        final job = FramePublishJobMapper.fromMemory(
          _memory(audience: audience),
          ownerId: 'u',
        );
        expect(job.visibility, audience.name);
      }
      expect(
        FramePublishJobMapper.fromMemory(
          _memory(audience: FrameAudience.public),
          ownerId: 'u',
        ).isPublic,
        isTrue,
      );
    });

    test('anchor type is the service\'s, not the UI label', () {
      expect(
        FramePublishJobMapper.fromMemory(_memory(), ownerId: 'u').anchorType,
        'hybrid',
      );
      expect(
        FramePublishJobMapper.fromMemory(_memory(ar: false), ownerId: 'u')
            .anchorType,
        'geo',
      );
    });

    test('headings are wrapped into 0-360', () {
      double heading(double h) => FramePublishJobMapper.fromMemory(
            _memory(heading: h),
            ownerId: 'u',
          ).headingDegrees!;

      expect(heading(-90), 270);
      expect(heading(450), 90);
      expect(heading(360), 0);
      expect(heading(double.nan), 0);
    });

    test('values the service would refuse are left out, not sent', () {
      final job = FramePublishJobMapper.fromMemory(
        _memory(pitch: 120, roll: -200, accuracy: 0),
        ownerId: 'u',
      );

      expect(job.pitchDegrees, isNull);
      expect(job.rollDegrees, isNull);
      expect(job.gpsAccuracyMeters, isNull);
    });

    test('limits are inclusive', () {
      final job = FramePublishJobMapper.fromMemory(
        _memory(pitch: -90, roll: 180, accuracy: 0.1),
        ownerId: 'u',
      );

      expect(job.pitchDegrees, -90);
      expect(job.rollDegrees, 180);
      expect(job.gpsAccuracyMeters, 0.1);
    });
  });

  group('photoOf', () {
    test('names the type from the bytes, not from how the frame was taken', () {
      final cases = <Uint8List, List<String>>{
        _jpeg: ['image/jpeg', 'frame-1.jpg'],
        _png: ['image/png', 'frame-1.png'],
        _webp: ['image/webp', 'frame-1.webp'],
        _heic: ['image/heic', 'frame-1.heic'],
      };
      cases.forEach((bytes, expected) {
        final photo = FramePublishJobMapper.photoOf(_memory(media: _photo(bytes)));
        expect(photo!.contentType, expected[0]);
        expect(photo.fileName, expected[1]);
      });
    });

    test('no photo for a frame without bytes', () {
      expect(FramePublishJobMapper.photoOf(_memory()), isNull);
      expect(
        FramePublishJobMapper.photoOf(
          _memory(media: const AnchorMediaAttachment(type: AnchorMediaType.cameraPhoto)),
        ),
        isNull,
      );
      expect(
        FramePublishJobMapper.photoOf(_memory(media: _photo(Uint8List(0)))),
        isNull,
      );
    });

    test('no photo for bytes that are not an accepted image', () {
      expect(
        FramePublishJobMapper.photoOf(
          _memory(media: _photo(Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]))),
        ),
        isNull,
      );
      expect(
        FramePublishJobMapper.photoOf(_memory(media: _photo(Uint8List.fromList([0xFF])))),
        isNull,
      );
    });

    test('recordings and 3D objects are not uploaded yet', () {
      for (final type in [AnchorMediaType.arRecording, AnchorMediaType.arModel]) {
        final media = AnchorMediaAttachment(type: type, bytes: _jpeg);
        expect(FramePublishJobMapper.photoOf(_memory(media: media)), isNull);
      }
    });

    test('snapshots and imported photos are photos', () {
      for (final type in [
        AnchorMediaType.arSnapshot,
        AnchorMediaType.importedPhoto,
      ]) {
        final media = AnchorMediaAttachment(type: type, bytes: _png);
        expect(FramePublishJobMapper.photoOf(_memory(media: media)), isNotNull);
      }
    });
  });

  group('FramePublishJobMapper.videoOf', () {
    AnchorMemory recording({
      String? filePath = '/rec/clip.mp4',
      String? format = 'mp4',
      Duration? duration = const Duration(seconds: 12),
    }) =>
        _memory(
          media: AnchorMediaAttachment(
            type: AnchorMediaType.arRecording,
            filePath: filePath,
            outputFormat: format,
            duration: duration,
          ),
        );

    test('a short mp4 with a poster is a video', () {
      final result = FramePublishJobMapper.videoOf(
        recording(duration: const Duration(milliseconds: 12000, microseconds: 400)),
        posterBytes: _jpeg,
      );

      expect(result.refusal, isNull);
      final video = result.video!;
      expect(video.filePath, '/rec/clip.mp4');
      expect(video.fileName, 'frame-1.mp4');
      expect(video.durationMillis, 12001);
      expect(video.contentType, 'video/mp4');
      expect(video.poster.contentType, 'image/jpeg');
      expect(video.poster.fileName, 'frame-1-poster.jpg');
    });

    test('an undeclared format is accepted; the file header is checked later',
        () {
      expect(
        FramePublishJobMapper.videoOf(recording(format: null), posterBytes: _jpeg)
            .video,
        isNotNull,
      );
    });

    test('refusals say why', () {
      VideoPublishRefusal? why(AnchorMemory m, {bool longer = false}) =>
          FramePublishJobMapper.videoOf(
            m,
            allowLongerVideos: longer,
            posterBytes: _jpeg,
          ).refusal;

      expect(why(recording(filePath: null)), VideoPublishRefusal.notAVideoFile);
      expect(why(recording(filePath: '  ')), VideoPublishRefusal.notAVideoFile);
      expect(why(recording(format: 'mov')), VideoPublishRefusal.notAVideoFile);
      expect(why(recording(duration: null)), VideoPublishRefusal.unknownLength);
      expect(
        why(recording(duration: Duration.zero)),
        VideoPublishRefusal.unknownLength,
      );
      expect(
        why(recording(duration: const Duration(seconds: 31))),
        VideoPublishRefusal.tooLong,
      );
      expect(
        why(recording(duration: const Duration(seconds: 61)), longer: true),
        VideoPublishRefusal.overCeiling,
      );
    });

    test('allowing longer videos lets up to 60 s through', () {
      final memory = recording(duration: const Duration(seconds: 45));

      expect(
        FramePublishJobMapper.videoOf(memory, posterBytes: _jpeg).refusal,
        VideoPublishRefusal.tooLong,
      );
      expect(
        FramePublishJobMapper.videoOf(
          memory,
          allowLongerVideos: true,
          posterBytes: _jpeg,
        ).video?.durationMillis,
        45000,
      );
    });

    test('without a usable poster the recording is held back', () {
      for (final poster in [
        null,
        Uint8List(0),
        Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]),
      ]) {
        expect(
          FramePublishJobMapper.videoOf(recording(), posterBytes: poster).refusal,
          VideoPublishRefusal.noPoster,
        );
      }
    });

    test('the recording attachment\'s own bytes are the cover', () {
      final memory = _memory(
        media: AnchorMediaAttachment(
          type: AnchorMediaType.arRecording,
          filePath: '/rec/clip.mp4',
          outputFormat: 'mp4',
          duration: const Duration(seconds: 12),
          bytes: _jpeg,
        ),
      );

      final result = FramePublishJobMapper.videoOf(memory);

      expect(result.refusal, isNull);
      expect(result.video?.poster.bytes, _jpeg);
    });

    test('a cover from the media store is used when the frame has none', () {
      final job = FramePublishJobMapper.fromMemory(
        recording(),
        ownerId: 'u-1',
        storedBytes: _jpeg,
      );

      expect(job.video?.poster.bytes, _jpeg);
      expect(job.photo, isNull);
    });

    test('a given cover wins over the attachment\'s', () {
      final other = Uint8List.fromList(
        [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1],
      );
      final memory = _memory(
        media: AnchorMediaAttachment(
          type: AnchorMediaType.arRecording,
          filePath: '/rec/clip.mp4',
          outputFormat: 'mp4',
          duration: const Duration(seconds: 12),
          bytes: _jpeg,
        ),
      );

      final video =
          FramePublishJobMapper.videoOf(memory, posterBytes: other).video;

      expect(video?.poster.contentType, 'image/png');
    });

    test('photos and frames without media have no video and no refusal', () {
      final photo = FramePublishJobMapper.videoOf(
        _memory(media: _photo(_jpeg)),
        posterBytes: _jpeg,
      );
      final none = FramePublishJobMapper.videoOf(_memory(), posterBytes: _jpeg);

      expect(photo.video, isNull);
      expect(photo.refusal, isNull);
      expect(none.video, isNull);
      expect(none.refusal, isNull);
    });

    test('with video publishing off a recording is held, a photo is not', () {
      final held = FramePublishJobMapper.fromMemory(
        recording(),
        ownerId: 'u-1',
        posterBytes: _jpeg,
        publishVideos: false,
      );
      final photo = FramePublishJobMapper.fromMemory(
        _memory(media: _photo(_jpeg)),
        ownerId: 'u-1',
        publishVideos: false,
      );

      expect(held.video, isNull);
      expect(held.videoRefusal, VideoPublishRefusal.notEnabled);
      expect(photo.photo, isNotNull);
      expect(photo.videoRefusal, isNull);
    });

    test('fromMemory carries the video or the refusal into the job', () {
      final ready = FramePublishJobMapper.fromMemory(
        recording(),
        ownerId: 'u-1',
        posterBytes: _jpeg,
      );
      final held = FramePublishJobMapper.fromMemory(
        recording(duration: const Duration(seconds: 50)),
        ownerId: 'u-1',
        posterBytes: _jpeg,
      );

      expect(ready.photo, isNull);
      expect(ready.video, isNotNull);
      expect(ready.videoRefusal, isNull);
      expect(held.video, isNull);
      expect(held.videoRefusal, VideoPublishRefusal.tooLong);
    });
  });
}
