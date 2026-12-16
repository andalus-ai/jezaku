import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/sync/outbox/anchor_memory_job_source.dart';
import 'package:jejaku/features/sync/outbox/frame_publisher.dart';

final _jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 0, 0x10]);

AnchorMemory _memory(String id, {AnchorMediaAttachment? media}) {
  return AnchorMemory(
    id: id,
    title: 'Frame',
    caption: 'Hello',
    distanceLabel: '10 m',
    capturedAgo: 'Just now',
    locationLabel: 'Here',
    latitude: -6.9,
    longitude: 107.6,
    reactions: 0,
    captureMetadata: const AnchorCaptureMetadata(
      altitudeMeters: 10,
      headingDegrees: 90,
      pitchDegrees: 0,
      rollDegrees: 0,
      gpsAccuracyMeters: 4,
      anchorType: 'geo',
      captureSource: 'test',
    ),
    mediaAttachment: media,
  );
}

void main() {
  test('uses the current frame as it is stored now', () {
    final memories = [_memory('a')];
    final source = AnchorMemoryJobSource(
      memories: () => memories,
      mediaBytes: (_) => null,
    );

    expect(source.jobFor('a', ownerId: 'u-1')?.caption, 'Hello');

    memories[0] = _memory('a').copyWith(caption: 'Edited while waiting');
    expect(
      source.jobFor('a', ownerId: 'u-1')?.caption,
      'Edited while waiting',
    );
  });

  test('a frame deleted on the device gives no job', () {
    final source = AnchorMemoryJobSource(
      memories: () => const <AnchorMemory>[],
      mediaBytes: (_) => null,
    );
    expect(source.jobFor('gone', ownerId: 'u-1'), isNull);
  });

  test('takes the photo from the media store when the frame has no bytes', () {
    final asked = <String>[];
    final source = AnchorMemoryJobSource(
      memories: () => [
        _memory(
          'a',
          media: const AnchorMediaAttachment(
            type: AnchorMediaType.cameraPhoto,
            mediaId: 'media-7',
          ),
        ),
      ],
      mediaBytes: (id) {
        asked.add(id);
        return _jpeg;
      },
    );

    final job = source.jobFor('a', ownerId: 'u-1');

    expect(asked, ['media-7']);
    expect(job?.photo?.contentType, 'image/jpeg');
    expect(job?.photo?.bytes, _jpeg);
    expect(job?.ownerId, 'u-1');
  });

  test('a frame without any photo bytes still gives a job without a photo', () {
    final source = AnchorMemoryJobSource(
      memories: () => [
        _memory(
          'a',
          media: const AnchorMediaAttachment(
            type: AnchorMediaType.cameraPhoto,
            mediaId: 'media-7',
          ),
        ),
      ],
      mediaBytes: (_) => null,
    );
    final job = source.jobFor('a', ownerId: 'u-1');
    expect(job, isNotNull);
    expect(job!.photo, isNull);
  });

  group('recordings', () {
    AnchorMemory clip() => _memory(
          'rec',
          media: const AnchorMediaAttachment(
            type: AnchorMediaType.arRecording,
            filePath: '/rec/clip.mp4',
            outputFormat: 'mp4',
            duration: Duration(seconds: 45),
          ),
        );

    test('are held back when nothing makes a poster', () {
      final source = AnchorMemoryJobSource(
        memories: () => [clip()],
        mediaBytes: (_) => null,
        publishVideos: true,
        allowLongerVideos: () => true,
      );

      final job = source.jobFor('rec', ownerId: 'u-1')!;

      expect(job.video, isNull);
      expect(job.videoRefusal, VideoPublishRefusal.noPoster);
    });

    test('the cap applies until the person allows longer videos', () {
      var allowed = false;
      final source = AnchorMemoryJobSource(
        memories: () => [clip()],
        mediaBytes: (_) => null,
        publishVideos: true,
        allowLongerVideos: () => allowed,
        posterBytes: (_) => _jpeg,
      );

      expect(
        source.jobFor('rec', ownerId: 'u-1')!.videoRefusal,
        VideoPublishRefusal.tooLong,
      );

      allowed = true;
      expect(source.jobFor('rec', ownerId: 'u-1')!.video, isNotNull);
    });

    test('without a setting the cap applies', () {
      final source = AnchorMemoryJobSource(
        memories: () => [clip()],
        mediaBytes: (_) => null,
        publishVideos: true,
        posterBytes: (_) => _jpeg,
      );

      expect(
        source.jobFor('rec', ownerId: 'u-1')!.videoRefusal,
        VideoPublishRefusal.tooLong,
      );
    });

    test('stay on the device unless video publishing is switched on', () {
      final source = AnchorMemoryJobSource(
        memories: () => [clip()],
        mediaBytes: (_) => null,
        allowLongerVideos: () => true,
        posterBytes: (_) => _jpeg,
      );

      final job = source.jobFor('rec', ownerId: 'u-1')!;

      expect(job.video, isNull);
      expect(job.videoRefusal, VideoPublishRefusal.notEnabled);
    });

    test('photos are unaffected by the switch', () {
      final source = AnchorMemoryJobSource(
        memories: () => [
          _memory(
            'p',
            media: AnchorMediaAttachment(
              type: AnchorMediaType.cameraPhoto,
              bytes: _jpeg,
            ),
          ),
        ],
        mediaBytes: (_) => null,
      );

      final job = source.jobFor('p', ownerId: 'u-1')!;

      expect(job.photo, isNotNull);
      expect(job.videoRefusal, isNull);
    });
  });
}
