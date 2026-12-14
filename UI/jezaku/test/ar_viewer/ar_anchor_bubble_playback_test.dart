import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/models/ar_memory_projection.dart';
import 'package:jejaku/features/ar_viewer/widgets/ar_anchor_bubble.dart';
import 'package:jejaku/features/ar_viewer/widgets/ar_frame_card_play_badge.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/playback/models/playback_state.dart';
import 'package:jejaku/features/playback/services/playback_budget.dart';
import 'package:jejaku/features/playback/states/playback_providers.dart';
import 'package:jejaku/features/settings/models/app_settings.dart';
import 'package:jejaku/features/settings/states/settings_providers.dart';
import 'package:jezaku_ar/jezaku_ar.dart';
import 'package:material_ui/material_ui.dart';

import '../playback/support/fake_video_player_port.dart';

const _path = '/clips/a.mp4';

ARMemoryProjection _anchor({
  AnchorMediaAttachment? attachment = const AnchorMediaAttachment(
    type: AnchorMediaType.arRecording,
    filePath: _path,
  ),
  JejakuPlacementQuality quality = JejakuPlacementQuality.stable,
}) {
  final memory = AnchorMemory(
    id: 'a',
    title: 'Old town frame',
    caption: '',
    distanceLabel: '12 m',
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
  return ARMemoryProjection(
    memory: memory,
    projection: JejakuAnchorProjection(
      anchor: memory.toJejakuGeoAnchor(),
      localPosition: const ARVector3(0, 0, -12),
      distanceMeters: 12,
      horizontalDistanceMeters: 12,
      bearingDegrees: 0,
      relativeHeadingDegrees: 0,
      relativePitchDegrees: 0,
      alignmentX: 0,
      alignmentY: 0,
      isInFront: true,
      isWithinFov: true,
      isWithinRange: true,
      assessment: JejakuPlacementAssessment(quality: quality, score: 0.8),
    ),
  );
}

/// The real settings with video autoplay forced to a known value.
class _Settings extends AppSettingsController {
  _Settings({required this.autoplay});

  final bool autoplay;

  @override
  AppSettings build() => super.build().copyWith(autoplayVideos: autoplay);
}

class _Rig {
  _Rig({
    Map<String, List<int>>? files,
    this.autoplay = false,
    this.reduceMotion = false,
  }) : probe = FakeVideoFileProbe(files ?? {_path: mp4Head});

  final bool autoplay;
  final bool reduceMotion;

  final FakeVideoFileProbe probe;
  final List<FakeVideoPlayerPort> ports = [];
  final PlaybackBudget budget = PlaybackBudget();
  int focusTaps = 0;

  Widget host(ARMemoryProjection anchor, {required bool isFocused}) {
    return ProviderScope(
      overrides: [
        appSettingsProvider.overrideWith(() => _Settings(autoplay: autoplay)),
        videoFileProbeProvider.overrideWithValue(probe),
        playbackBudgetProvider.overrideWithValue(budget),
        videoPlayerPortFactoryProvider.overrideWithValue((path) {
          final port = FakeVideoPlayerPort();
          ports.add(port);
          return port;
        }),
      ],
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: reduceMotion,
          ),
          child: child!,
        ),
        home: Scaffold(
          body: Center(
            child: ARAnchorBubble(
              anchor: anchor,
              isFocused: isFocused,
              stopNumber: null,
              wallTitles: const [],
              onTap: () => focusTaps++,
            ),
          ),
        ),
      ),
    );
  }
}

final _bubble = find.byKey(const ValueKey('ar_anchor_bubble_a'));

/// The repeat guard ignores a second tap within half a second; wait it out in
/// real time (widget tests do not move DateTime.now).
Future<void> _waitOutRepeatGuard(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 600)),
  );
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
}

void main() {
  group('tapping a frame card', () {
    testWidgets('an unfocused card is focused and opens no decoder',
        (tester) async {
      final rig = _Rig();
      await tester.pumpWidget(rig.host(_anchor(), isFocused: false));

      await tester.tap(_bubble);
      await _settle(tester);

      expect(rig.focusTaps, 1);
      expect(rig.ports, isEmpty);
      expect(find.byType(ARFrameCardPlayBadge), findsNothing);
    });

    testWidgets('a focused recording card shows the play hint', (tester) async {
      final rig = _Rig();
      await tester.pumpWidget(rig.host(_anchor(), isFocused: true));

      expect(find.byType(ARFrameCardPlayBadge), findsOneWidget);
      expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
      expect(rig.ports, isEmpty);
    });

    testWidgets('a focused tap plays the recording inside the card',
        (tester) async {
      final rig = _Rig();
      await tester.pumpWidget(rig.host(_anchor(), isFocused: true));

      await tester.tap(_bubble);
      await _settle(tester);

      expect(rig.focusTaps, 0, reason: 'the tap played, it did not refocus');
      expect(rig.ports, hasLength(1));
      expect(rig.ports.single.calls, ['initialize', 'play']);
      expect(find.byKey(const Key('fake_video_view')), findsOneWidget);
      expect(rig.budget.holds('a'), isTrue);
    });

    testWidgets('tapping again pauses it', (tester) async {
      final rig = _Rig();
      await tester.pumpWidget(rig.host(_anchor(), isFocused: true));
      await tester.tap(_bubble);
      await _settle(tester);
      await _waitOutRepeatGuard(tester);

      await tester.tap(_bubble);
      await _settle(tester);

      expect(rig.ports.single.calls.last, 'pause');
      expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
      expect(rig.budget.holds('a'), isFalse);
    });

    testWidgets('a double-fired tap plays once', (tester) async {
      final rig = _Rig();
      await tester.pumpWidget(rig.host(_anchor(), isFocused: true));

      await tester.tap(_bubble);
      await tester.tap(_bubble);
      await _settle(tester);

      expect(rig.ports, hasLength(1));
      expect(rig.ports.single.calls, ['initialize', 'play']);
    });

    testWidgets('a focused card with a photo only refocuses', (tester) async {
      final rig = _Rig();
      await tester.pumpWidget(
        rig.host(
          _anchor(
            attachment: const AnchorMediaAttachment(
              type: AnchorMediaType.arSnapshot,
            ),
          ),
          isFocused: true,
        ),
      );

      await tester.tap(_bubble);
      await _settle(tester);

      expect(rig.focusTaps, 1);
      expect(rig.ports, isEmpty);
      expect(find.byType(ARFrameCardPlayBadge), findsNothing);
    });
  });

  group('while a card plays', () {
    testWidgets('losing focus stops and releases the video', (tester) async {
      final rig = _Rig();
      await tester.pumpWidget(rig.host(_anchor(), isFocused: true));
      await tester.tap(_bubble);
      await _settle(tester);

      await tester.pumpWidget(rig.host(_anchor(), isFocused: false));
      await tester.pump();

      expect(rig.ports.single.disposed, isTrue);
      expect(rig.budget.activeCount, 0);
      expect(find.byKey(const Key('fake_video_view')), findsNothing);
    });

    testWidgets('leaving the app pauses it', (tester) async {
      final rig = _Rig();
      await tester.pumpWidget(rig.host(_anchor(), isFocused: true));
      await tester.tap(_bubble);
      await _settle(tester);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();

      expect(rig.ports.single.calls.last, 'pause');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    });

    testWidgets('placement turning unreliable pauses it', (tester) async {
      final rig = _Rig();
      await tester.pumpWidget(rig.host(_anchor(), isFocused: true));
      await tester.tap(_bubble);
      await _settle(tester);

      await tester.pumpWidget(
        rig.host(
          _anchor(quality: JejakuPlacementQuality.unreliable),
          isFocused: true,
        ),
      );
      await tester.pump();

      expect(rig.ports.single.calls.last, 'pause');
      expect(rig.ports.single.disposed, isFalse);
    });

    testWidgets('removing the card releases the decoder', (tester) async {
      final rig = _Rig();
      await tester.pumpWidget(rig.host(_anchor(), isFocused: true));
      await tester.tap(_bubble);
      await _settle(tester);

      await tester.pumpWidget(const SizedBox());

      expect(rig.ports.single.disposed, isTrue);
      expect(rig.budget.activeCount, 0);
    });
  });

  group('when the recording cannot play', () {
    testWidgets('a missing file says so on the card', (tester) async {
      final rig = _Rig(files: {});
      await tester.pumpWidget(rig.host(_anchor(), isFocused: true));

      await tester.tap(_bubble);
      await _settle(tester);

      expect(
        find.text('This video file is missing from your device.'),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);
      expect(rig.ports, isEmpty);
    });

    testWidgets('tapping a failed card checks the file again', (tester) async {
      final rig = _Rig(files: {});
      await tester.pumpWidget(rig.host(_anchor(), isFocused: true));
      await tester.tap(_bubble);
      await _settle(tester);

      rig.probe.files[_path] = mp4Head;
      await _waitOutRepeatGuard(tester);
      await tester.tap(_bubble);
      await _settle(tester);

      expect(rig.ports, hasLength(1));
      expect(find.byKey(const Key('fake_video_view')), findsOneWidget);
    });
  });

  group('autoplay (opt-in)', () {
    testWidgets('off by default: a focused card waits for a tap',
        (tester) async {
      final rig = _Rig();
      await tester.pumpWidget(rig.host(_anchor(), isFocused: true));
      await _settle(tester);

      expect(rig.ports, isEmpty);
    });

    testWidgets('on: a card that is already focused plays by itself',
        (tester) async {
      final rig = _Rig(autoplay: true);
      await tester.pumpWidget(rig.host(_anchor(), isFocused: true));
      await _settle(tester);
      await _settle(tester);

      expect(rig.ports, hasLength(1));
      expect(rig.ports.single.calls, ['initialize', 'play']);
      expect(find.byKey(const Key('fake_video_view')), findsOneWidget);
    });

    testWidgets('on: an unfocused card does not play', (tester) async {
      final rig = _Rig(autoplay: true);
      await tester.pumpWidget(rig.host(_anchor(), isFocused: false));
      await _settle(tester);

      expect(rig.ports, isEmpty);
    });

    testWidgets('on: gaining focus starts it and losing focus releases it',
        (tester) async {
      final rig = _Rig(autoplay: true);
      await tester.pumpWidget(rig.host(_anchor(), isFocused: false));
      await _settle(tester);

      await tester.pumpWidget(rig.host(_anchor(), isFocused: true));
      await _settle(tester);
      await _settle(tester);

      expect(rig.ports, hasLength(1));
      expect(rig.ports.single.calls, contains('play'));

      await tester.pumpWidget(rig.host(_anchor(), isFocused: false));
      await _settle(tester);

      expect(rig.ports.single.disposed, isTrue);
    });

    testWidgets('on: a person who pauses stays paused', (tester) async {
      final rig = _Rig(autoplay: true);
      await tester.pumpWidget(rig.host(_anchor(), isFocused: true));
      await _settle(tester);
      await _settle(tester);
      await _waitOutRepeatGuard(tester);

      await tester.tap(_bubble);
      await _settle(tester);
      await tester.pumpWidget(rig.host(_anchor(), isFocused: true));
      await _settle(tester);
      await _settle(tester);

      expect(rig.ports, hasLength(1));
      expect(rig.ports.single.calls.last, 'pause');
    });

    testWidgets('on, but reduced motion is set: no autoplay, a tap still plays',
        (tester) async {
      final rig = _Rig(autoplay: true, reduceMotion: true);
      await tester.pumpWidget(rig.host(_anchor(), isFocused: true));
      await _settle(tester);
      expect(rig.ports, isEmpty);

      await tester.tap(_bubble);
      await _settle(tester);

      expect(rig.ports, hasLength(1));
      expect(rig.ports.single.calls, contains('play'));
    });

    testWidgets('on, but placement is unreliable: no autoplay',
        (tester) async {
      final rig = _Rig(autoplay: true);
      await tester.pumpWidget(
        rig.host(
          _anchor(quality: JejakuPlacementQuality.unreliable),
          isFocused: true,
        ),
      );
      await _settle(tester);

      expect(rig.ports, isEmpty);
    });

    testWidgets('on: a photo card never autoplays', (tester) async {
      final rig = _Rig(autoplay: true);
      await tester.pumpWidget(
        rig.host(
          _anchor(
            attachment: const AnchorMediaAttachment(
              type: AnchorMediaType.arSnapshot,
            ),
          ),
          isFocused: true,
        ),
      );
      await _settle(tester);

      expect(rig.ports, isEmpty);
    });

    testWidgets('turning the setting on while a card is focused plays it',
        (tester) async {
      final rig = _Rig();
      await tester.pumpWidget(rig.host(_anchor(), isFocused: true));
      await _settle(tester);
      expect(rig.ports, isEmpty);

      ProviderScope.containerOf(tester.element(find.byType(ARAnchorBubble)))
          .read(appSettingsProvider.notifier)
          .setAutoplayVideos(true);
      await _settle(tester);
      await _settle(tester);

      expect(rig.ports, hasLength(1));
      expect(rig.ports.single.calls, contains('play'));
    });
  });

  group('ARFrameCardPlayBadge.kindFor', () {
    test('maps every phase', () {
      expect(ARFrameCardPlayBadge.kindFor(null), ARFrameCardBadgeKind.play);
      expect(
        ARFrameCardPlayBadge.kindFor(
          const PlaybackState(phase: PlaybackPhase.paused),
        ),
        ARFrameCardBadgeKind.play,
      );
      expect(
        ARFrameCardPlayBadge.kindFor(
          const PlaybackState(phase: PlaybackPhase.ended),
        ),
        ARFrameCardBadgeKind.replay,
      );
      for (final phase in [PlaybackPhase.loading, PlaybackPhase.buffering]) {
        expect(
          ARFrameCardPlayBadge.kindFor(PlaybackState(phase: phase)),
          ARFrameCardBadgeKind.busy,
        );
      }
      expect(
        ARFrameCardPlayBadge.kindFor(
          const PlaybackState.failed(PlaybackFailure.decodeFailed),
        ),
        ARFrameCardBadgeKind.error,
      );
      expect(
        ARFrameCardPlayBadge.kindFor(
          const PlaybackState(phase: PlaybackPhase.unsupported),
        ),
        ARFrameCardBadgeKind.error,
      );
      expect(
        ARFrameCardPlayBadge.kindFor(
          const PlaybackState(phase: PlaybackPhase.playing),
        ),
        isNull,
      );
    });
  });
}
