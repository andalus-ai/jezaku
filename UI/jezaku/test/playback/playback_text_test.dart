import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/playback/models/playback_state.dart';
import 'package:jejaku/features/playback/presentation/playback_text.dart';
import 'package:jejaku/l10n/l10n.dart';

void main() {
  group('formatPlaybackTime', () {
    test('formats minutes and seconds', () {
      expect(formatPlaybackTime(Duration.zero), '0:00');
      expect(formatPlaybackTime(const Duration(seconds: 5)), '0:05');
      expect(formatPlaybackTime(const Duration(seconds: 65)), '1:05');
      expect(formatPlaybackTime(const Duration(minutes: 12, seconds: 30)),
          '12:30');
    });

    test('adds hours when needed', () {
      expect(
        formatPlaybackTime(const Duration(hours: 1, minutes: 2, seconds: 3)),
        '1:02:03',
      );
    });

    test('drops fractions and treats negatives as zero', () {
      expect(formatPlaybackTime(const Duration(milliseconds: 5999)), '0:05');
      expect(formatPlaybackTime(const Duration(seconds: -4)), '0:00');
    });
  });

  group('playbackFailureText', () {
    for (final locale in appSupportedLocales) {
      test('every failure has its own sentence in ${locale.languageCode}',
          () async {
        final l10n = await AppLocalizations.delegate.load(locale);

        final texts = {
          for (final failure in PlaybackFailure.values)
            failure: playbackFailureText(l10n, failure),
        };

        expect(texts.values.every((text) => text.trim().isNotEmpty), isTrue);
        expect(texts.values.toSet(), hasLength(PlaybackFailure.values.length));
      });
    }
  });

  test('only transient failures are worth retrying', () {
    expect(playbackFailureIsRetryable(PlaybackFailure.networkFailed), isTrue);
    expect(playbackFailureIsRetryable(PlaybackFailure.decodeFailed), isTrue);
    expect(playbackFailureIsRetryable(PlaybackFailure.missingFile), isFalse);
    expect(
      playbackFailureIsRetryable(PlaybackFailure.unsupportedFormat),
      isFalse,
    );
    expect(playbackFailureIsRetryable(PlaybackFailure.notApproved), isFalse);
  });
}
