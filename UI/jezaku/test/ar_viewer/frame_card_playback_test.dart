import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_objects/services/builtin_spatial_types.dart';
import 'package:jejaku/features/ar_objects/services/spatial_interaction_dispatcher.dart';
import 'package:jejaku/features/ar_viewer/services/frame_card_playback.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/playback/services/playback_policy.dart';
import 'package:jezaku_ar/jezaku_ar.dart' show JejakuPlacementQuality;

AnchorMemory _memory({AnchorMediaAttachment? attachment}) {
  return AnchorMemory(
    id: 'frame-1',
    title: 'Frame',
    caption: '',
    distanceLabel: '5 m',
    capturedAgo: 'today',
    locationLabel: 'Bandung',
    latitude: -6.9,
    longitude: 107.6,
    reactions: 0,
    mediaAttachment: attachment,
    captureMetadata: const AnchorCaptureMetadata(
      altitudeMeters: 700,
      headingDegrees: 0,
      pitchDegrees: 0,
      rollDegrees: 0,
      gpsAccuracyMeters: 3,
      anchorType: 'geospatial',
      captureSource: 'test',
    ),
  );
}

const _recording = AnchorMediaAttachment(
  type: AnchorMediaType.arRecording,
  filePath: '/clips/a.mp4',
);

const _remoteVideo = AnchorMediaAttachment(
  type: AnchorMediaType.cameraPhoto,
  mediaId: 'media-1',
  isRemoteVideo: true,
);

SpatialInteractionDispatcher _dispatcher([DateTime Function()? now]) {
  return SpatialInteractionDispatcher(
    type: frameType,
    profile: defaultProfileFor(frameType),
    now: now,
  );
}

void main() {
  group('frameHasPlayableRecording', () {
    test('needs a recording with a local file', () {
      expect(frameHasPlayableRecording(_memory(attachment: _recording)), isTrue);
    });

    test('a recording without a file, a photo and no media are not playable',
        () {
      expect(
        frameHasPlayableRecording(
          _memory(
            attachment: const AnchorMediaAttachment(
              type: AnchorMediaType.arRecording,
            ),
          ),
        ),
        isFalse,
      );
      expect(
        frameHasPlayableRecording(
          _memory(
            attachment: const AnchorMediaAttachment(
              type: AnchorMediaType.arSnapshot,
              filePath: '/photos/a.jpg',
            ),
          ),
        ),
        isFalse,
      );
      expect(frameHasPlayableRecording(_memory()), isFalse);
    });
  });

  group('a published video', () {
    test('is playable and streamed, a local recording is not streamed', () {
      final remote = _memory(attachment: _remoteVideo);

      expect(frameHasPlayableRecording(remote), isTrue);
      expect(frameVideoIsRemote(remote), isTrue);
      expect(frameVideoIsRemote(_memory(attachment: _recording)), isFalse);
      expect(frameVideoIsRemote(_memory()), isFalse);
    });

    test('a plain photo is neither', () {
      final photo = _memory(
        attachment: const AnchorMediaAttachment(
          type: AnchorMediaType.cameraPhoto,
          mediaId: 'media-1',
        ),
      );

      expect(frameHasPlayableRecording(photo), isFalse);
      expect(frameVideoIsRemote(photo), isFalse);
    });

    test('a focused tap plays it, an unfocused tap focuses', () {
      final memory = _memory(attachment: _remoteVideo);

      expect(
        resolveFrameTap(
          memory: memory,
          isFocused: true,
          dispatcher: _dispatcher(),
        ),
        FrameTapResult.togglePlayback,
      );
      expect(
        resolveFrameTap(
          memory: memory,
          isFocused: false,
          dispatcher: _dispatcher(),
        ),
        FrameTapResult.focus,
      );
    });
  });

  group('resolveFrameTap', () {
    test('an unfocused frame is focused, even with a recording', () {
      expect(
        resolveFrameTap(
          memory: _memory(attachment: _recording),
          isFocused: false,
          dispatcher: _dispatcher(),
        ),
        FrameTapResult.focus,
      );
    });

    test('a focused frame with nothing to play keeps the old behaviour', () {
      expect(
        resolveFrameTap(
          memory: _memory(),
          isFocused: true,
          dispatcher: _dispatcher(),
        ),
        FrameTapResult.focus,
      );
    });

    test('a focused frame with a recording toggles playback', () {
      expect(
        resolveFrameTap(
          memory: _memory(attachment: _recording),
          isFocused: true,
          dispatcher: _dispatcher(),
        ),
        FrameTapResult.togglePlayback,
      );
    });

    test('a double-fired tap toggles once, a later tap toggles again', () {
      var now = DateTime.utc(2026, 12, 14);
      final dispatcher = _dispatcher(() => now);
      final memory = _memory(attachment: _recording);

      FrameTapResult tap() => resolveFrameTap(
            memory: memory,
            isFocused: true,
            dispatcher: dispatcher,
          );

      expect(tap(), FrameTapResult.togglePlayback);
      now = now.add(const Duration(milliseconds: 100));
      expect(tap(), FrameTapResult.none);
      now = now.add(const Duration(seconds: 1));
      expect(tap(), FrameTapResult.togglePlayback);
    });
  });

  group('shouldAutoplayFrameCard', () {
    PlaybackDecision decision({
      bool autoplay = true,
      bool reducedMotion = false,
      JejakuPlacementQuality quality = JejakuPlacementQuality.stable,
    }) {
      return decidePlayback(
        frameCardPlaybackContext(
          isFocused: true,
          quality: quality,
          appInForeground: true,
          reducedMotion: reducedMotion,
          autoplayEnabled: autoplay,
        ),
      );
    }

    bool should({
      bool canPlay = true,
      bool focused = true,
      bool hasPlayer = false,
      PlaybackDecision? by,
    }) {
      return shouldAutoplayFrameCard(
        canPlayRecording: canPlay,
        isFocused: focused,
        hasPlayer: hasPlayer,
        decision: by ?? decision(),
      );
    }

    test('a focused, playable card with the setting on autoplays', () {
      expect(should(), isTrue);
    });

    test('nothing autoplays when the setting is off', () {
      expect(should(by: decision(autoplay: false)), isFalse);
    });

    test('nothing autoplays under reduced motion or unreliable placement',
        () {
      expect(should(by: decision(reducedMotion: true)), isFalse);
      expect(
        should(by: decision(quality: JejakuPlacementQuality.unreliable)),
        isFalse,
      );
    });

    test('not for an unfocused card, a card with nothing to play, or one '
        'that already has a player', () {
      expect(should(focused: false), isFalse);
      expect(should(canPlay: false), isFalse);
      expect(should(hasPlayer: true), isFalse);
    });
  });

  group('frameCardPlaybackContext', () {
    test('unreliable placement counts as unstable tracking', () {
      final context = frameCardPlaybackContext(
        isFocused: true,
        quality: JejakuPlacementQuality.unreliable,
        appInForeground: true,
        reducedMotion: false,
      );

      expect(context.trackingStable, isFalse);
    });

    test('every other quality is stable enough to play', () {
      for (final quality in JejakuPlacementQuality.values
          .where((q) => q != JejakuPlacementQuality.unreliable)) {
        expect(
          frameCardPlaybackContext(
            isFocused: true,
            quality: quality,
            appInForeground: true,
            reducedMotion: false,
          ).trackingStable,
          isTrue,
          reason: '$quality',
        );
      }
    });

    test('autoplay follows the setting and defaults to off', () {
      final context = frameCardPlaybackContext(
        isFocused: true,
        quality: JejakuPlacementQuality.stable,
        appInForeground: true,
        reducedMotion: false,
      );

      expect(context.autoplayEnabled, isFalse);
      expect(context.isVisible, isTrue);
      expect(
        frameCardPlaybackContext(
          isFocused: true,
          quality: JejakuPlacementQuality.stable,
          appInForeground: true,
          reducedMotion: false,
          autoplayEnabled: true,
        ).autoplayEnabled,
        isTrue,
      );
    });
  });
}
