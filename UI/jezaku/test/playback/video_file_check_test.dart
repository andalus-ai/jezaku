import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/playback/models/playback_state.dart';
import 'package:jejaku/features/playback/services/video_file_check.dart';

import 'support/fake_video_player_port.dart';

void main() {
  group('checkVideoFile', () {
    test('accepts a file that starts like an MP4', () async {
      final probe = FakeVideoFileProbe({'/a.mp4': mp4Head});

      expect(await checkVideoFile('/a.mp4', probe: probe), VideoFileVerdict.ok);
    });

    test('a QuickTime file (also ftyp) is accepted', () async {
      final head = [...mp4Head]..replaceRange(8, 12, [0x71, 0x74, 0x20, 0x20]);
      final probe = FakeVideoFileProbe({'/a.mov': head});

      expect(await checkVideoFile('/a.mov', probe: probe), VideoFileVerdict.ok);
    });

    test('a missing file', () async {
      final probe = FakeVideoFileProbe({});

      expect(
        await checkVideoFile('/gone.mp4', probe: probe),
        VideoFileVerdict.missing,
      );
    });

    test('an empty file', () async {
      final probe = FakeVideoFileProbe({'/e.mp4': const <int>[]});

      expect(
        await checkVideoFile('/e.mp4', probe: probe),
        VideoFileVerdict.empty,
      );
    });

    test('a file that is not an MP4 container', () async {
      final probe = FakeVideoFileProbe({
        '/photo.mp4': [0xFF, 0xD8, 0xFF, 0xE0, 0, 0, 0, 0, 0, 0, 0, 0],
      });

      expect(
        await checkVideoFile('/photo.mp4', probe: probe),
        VideoFileVerdict.unsupportedContainer,
      );
    });

    test('a file shorter than the container header', () async {
      final probe = FakeVideoFileProbe({
        '/short.mp4': [0, 0, 0, 0x18, 0x66],
      });

      expect(
        await checkVideoFile('/short.mp4', probe: probe),
        VideoFileVerdict.unsupportedContainer,
      );
    });
  });

  test('each verdict maps to the failure the person sees', () {
    expect(VideoFileVerdict.ok.failure, isNull);
    expect(VideoFileVerdict.missing.failure, PlaybackFailure.missingFile);
    expect(VideoFileVerdict.empty.failure, PlaybackFailure.missingFile);
    expect(
      VideoFileVerdict.unsupportedContainer.failure,
      PlaybackFailure.unsupportedFormat,
    );
  });

  group('IoVideoFileProbe on real files', () {
    late Directory dir;

    setUp(() => dir = Directory.systemTemp.createTempSync('video_check_'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('reads length and head, and reports a missing file as null',
        () async {
      final file = File('${dir.path}/clip.mp4')..writeAsBytesSync(mp4Head);
      const probe = IoVideoFileProbe();

      expect(await probe.length(file.path), mp4Head.length);
      expect(await probe.readHead(file.path, 8), mp4Head.take(8).toList());
      expect(await probe.length('${dir.path}/nope.mp4'), isNull);
      expect(await probe.readHead('${dir.path}/nope.mp4', 8), isEmpty);
      expect(await checkVideoFile(file.path), VideoFileVerdict.ok);
    });
  });
}
