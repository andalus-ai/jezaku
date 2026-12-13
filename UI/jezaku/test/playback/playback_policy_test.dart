import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/playback/services/playback_policy.dart';

PlaybackContext _context({
  bool isVisible = true,
  bool isFocused = true,
  bool reducedMotion = false,
  bool autoplayEnabled = true,
  bool appInForeground = true,
  bool trackingStable = true,
  bool lowPower = false,
  bool hasDecoderSlot = true,
}) {
  return PlaybackContext(
    isVisible: isVisible,
    isFocused: isFocused,
    reducedMotion: reducedMotion,
    autoplayEnabled: autoplayEnabled,
    appInForeground: appInForeground,
    trackingStable: trackingStable,
    lowPower: lowPower,
    hasDecoderSlot: hasDecoderSlot,
  );
}

void main() {
  test('a visible, focused frame on a calm device may autoplay', () {
    final decision = decidePlayback(_context());

    expect(decision.canStart, isTrue);
    expect(decision.canContinue, isTrue);
    expect(decision.canAutoplay, isTrue);
    expect(decision.blocks, isEmpty);
  });

  group('hard blocks stop every kind of playback', () {
    final cases = {
      PlaybackBlock.notVisible: _context(isVisible: false),
      PlaybackBlock.appInBackground: _context(appInForeground: false),
      PlaybackBlock.noDecoderSlot: _context(hasDecoderSlot: false),
    };

    for (final entry in cases.entries) {
      test('${entry.key}', () {
        final decision = decidePlayback(entry.value);

        expect(decision.canStart, isFalse);
        expect(decision.canContinue, isFalse);
        expect(decision.canAutoplay, isFalse);
        expect(decision.blocks, contains(entry.key));
      });
    }
  });

  group('soft blocks stop only autoplay', () {
    final cases = {
      PlaybackBlock.notFocused: _context(isFocused: false),
      PlaybackBlock.reducedMotion: _context(reducedMotion: true),
      PlaybackBlock.autoplayDisabled: _context(autoplayEnabled: false),
      PlaybackBlock.lowPower: _context(lowPower: true),
    };

    for (final entry in cases.entries) {
      test('${entry.key}', () {
        final decision = decidePlayback(entry.value);

        expect(decision.canStart, isTrue, reason: 'an explicit press works');
        expect(decision.canContinue, isTrue);
        expect(decision.canAutoplay, isFalse);
        expect(decision.blocks, {entry.key});
      });
    }
  });

  test('losing tracking pauses a running player and blocks autoplay', () {
    final decision = decidePlayback(_context(trackingStable: false));

    expect(decision.canStart, isTrue);
    expect(decision.canContinue, isFalse);
    expect(decision.canAutoplay, isFalse);
    expect(decision.blocks, {PlaybackBlock.trackingUnstable});
  });

  test('every blocking reason is reported together', () {
    final decision = decidePlayback(
      _context(
        isVisible: false,
        isFocused: false,
        reducedMotion: true,
        autoplayEnabled: false,
        appInForeground: false,
        trackingStable: false,
        lowPower: true,
        hasDecoderSlot: false,
      ),
    );

    expect(decision.blocks, PlaybackBlock.values.toSet());
    expect(decision.canStart, isFalse);
    expect(decision.canContinue, isFalse);
    expect(decision.canAutoplay, isFalse);
  });

  test('the reported blocks cannot be changed by the caller', () {
    final decision = decidePlayback(_context(isFocused: false));

    expect(
      () => decision.blocks.add(PlaybackBlock.lowPower),
      throwsUnsupportedError,
    );
  });

  test('an invisible frame never plays, whatever else is true', () {
    for (final focused in [true, false]) {
      for (final reduced in [true, false]) {
        final decision = decidePlayback(
          _context(isVisible: false, isFocused: focused, reducedMotion: reduced),
        );
        expect(decision.canStart, isFalse);
        expect(decision.canContinue, isFalse);
        expect(decision.canAutoplay, isFalse);
      }
    }
  });
}
