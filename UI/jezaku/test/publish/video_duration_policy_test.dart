import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/publish/services/video_duration_policy.dart';

void main() {
  group('assessVideoDuration', () {
    test('the numbers are the agreed ones', () {
      expect(defaultVideoCap, const Duration(seconds: 30));
      expect(videoHardCeiling, const Duration(seconds: 60));
    });

    test('within the cap is ok, including the cap itself', () {
      expect(
        assessVideoDuration(const Duration(milliseconds: 1)),
        VideoDurationVerdict.ok,
      );
      expect(
        assessVideoDuration(const Duration(seconds: 30)),
        VideoDurationVerdict.ok,
      );
    });

    test('between the cap and the ceiling is overCap', () {
      expect(
        assessVideoDuration(const Duration(seconds: 30, milliseconds: 1)),
        VideoDurationVerdict.overCap,
      );
      expect(
        assessVideoDuration(const Duration(seconds: 60)),
        VideoDurationVerdict.overCap,
      );
    });

    test('past the ceiling is overCeiling', () {
      expect(
        assessVideoDuration(const Duration(seconds: 60, milliseconds: 1)),
        VideoDurationVerdict.overCeiling,
      );
      expect(
        assessVideoDuration(const Duration(hours: 1)),
        VideoDurationVerdict.overCeiling,
      );
    });

    test('a missing, zero or negative length is unknown', () {
      expect(assessVideoDuration(null), VideoDurationVerdict.unknown);
      expect(assessVideoDuration(Duration.zero), VideoDurationVerdict.unknown);
      expect(
        assessVideoDuration(const Duration(seconds: -3)),
        VideoDurationVerdict.unknown,
      );
    });

    test('a custom cap is honoured, but never above the ceiling', () {
      expect(
        assessVideoDuration(
          const Duration(seconds: 15),
          cap: const Duration(seconds: 10),
        ),
        VideoDurationVerdict.overCap,
      );
      expect(
        assessVideoDuration(
          const Duration(seconds: 45),
          cap: const Duration(minutes: 5),
        ),
        VideoDurationVerdict.ok,
      );
      expect(
        assessVideoDuration(
          const Duration(seconds: 61),
          cap: const Duration(minutes: 5),
        ),
        VideoDurationVerdict.overCeiling,
      );
    });
  });

  group('mayPublishVideo', () {
    test('only ok by default, overCap with the opt-in, never past the ceiling',
        () {
      expect(mayPublishVideo(VideoDurationVerdict.ok), isTrue);
      expect(mayPublishVideo(VideoDurationVerdict.overCap), isFalse);
      expect(
        mayPublishVideo(VideoDurationVerdict.overCap, allowLonger: true),
        isTrue,
      );
      for (final blocked in [
        VideoDurationVerdict.overCeiling,
        VideoDurationVerdict.unknown,
      ]) {
        expect(mayPublishVideo(blocked), isFalse);
        expect(mayPublishVideo(blocked, allowLonger: true), isFalse);
      }
    });
  });

  group('publishableDurationMillis', () {
    test('is the length in milliseconds for a publishable video', () {
      expect(
        publishableDurationMillis(const Duration(seconds: 12, milliseconds: 500)),
        12500,
      );
    });

    test('rounds up so it is never shorter than the clip', () {
      expect(
        publishableDurationMillis(const Duration(microseconds: 12000400)),
        12001,
      );
      expect(publishableDurationMillis(const Duration(microseconds: 1)), 1);
    });

    test('is null when the video may not be published', () {
      expect(publishableDurationMillis(null), isNull);
      expect(publishableDurationMillis(const Duration(seconds: 45)), isNull);
      expect(publishableDurationMillis(const Duration(seconds: 90)), isNull);
    });

    test('the longer length needs the opt-in and stops at the ceiling', () {
      expect(
        publishableDurationMillis(
          const Duration(seconds: 45),
          allowLonger: true,
        ),
        45000,
      );
      expect(
        publishableDurationMillis(
          const Duration(seconds: 61),
          allowLonger: true,
        ),
        isNull,
      );
      expect(
        publishableDurationMillis(
          const Duration(seconds: 60),
          allowLonger: true,
        ),
        60000,
      );
    });
  });
}
