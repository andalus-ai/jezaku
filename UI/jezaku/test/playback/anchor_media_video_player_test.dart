import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/widgets/anchor_media_detail_sheet.dart';
import 'package:jejaku/features/home/widgets/anchor_media_video_player.dart';
import 'package:jejaku/features/playback/services/playback_budget.dart';
import 'package:jejaku/features/playback/states/playback_providers.dart';
import 'package:jejaku/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_video_player_port.dart';

const _path = '/clips/a.mp4';

class _Rig {
  _Rig({Map<String, List<int>>? files, this.aspectRatio = 16 / 9})
      : probe = FakeVideoFileProbe(files ?? {_path: mp4Head});

  final FakeVideoFileProbe probe;
  final double aspectRatio;
  final List<FakeVideoPlayerPort> ports = [];
  final PlaybackBudget budget = PlaybackBudget();

  Widget host(Widget child) {
    return ProviderScope(
      overrides: [
        videoFileProbeProvider.overrideWithValue(probe),
        playbackBudgetProvider.overrideWithValue(budget),
        videoPlayerPortFactoryProvider.overrideWithValue((path) {
          final port = FakeVideoPlayerPort(aspectRatio: aspectRatio);
          ports.add(port);
          return port;
        }),
      ],
      child: MaterialApp(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: appSupportedLocales,
        home: Scaffold(body: child),
      ),
    );
  }
}

Widget _player() {
  return const SingleChildScrollView(
    child: AnchorMediaVideoPlayer(
      filePath: _path,
      poster: SizedBox(height: 100, child: Text('poster')),
    ),
  );
}

void main() {
  group('AnchorMediaVideoPlayer', () {
    testWidgets('shows the poster and opens no decoder until play is pressed',
        (tester) async {
      final rig = _Rig();
      await tester.pumpWidget(rig.host(_player()));

      expect(find.text('poster'), findsOneWidget);
      expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
      expect(rig.ports, isEmpty);
    });

    testWidgets('play opens the file, shows the picture and the controls',
        (tester) async {
      final rig = _Rig();
      await tester.pumpWidget(rig.host(_player()));

      await tester.tap(find.byIcon(Icons.play_arrow_rounded));
      await tester.pump();
      await tester.pump();

      expect(rig.ports, hasLength(1));
      expect(rig.ports.single.calls, ['initialize', 'play']);
      expect(find.byKey(const Key('fake_video_view')), findsOneWidget);
      expect(find.text('poster'), findsNothing);
      expect(find.byTooltip('Pause'), findsOneWidget);
      expect(rig.budget.holds(_path), isTrue);
    });

    testWidgets('pausing from the controls pauses the decoder',
        (tester) async {
      final rig = _Rig();
      await tester.pumpWidget(rig.host(_player()));
      await tester.tap(find.byIcon(Icons.play_arrow_rounded));
      await tester.pump();
      await tester.pump();

      await tester.tap(find.byTooltip('Pause'));
      await tester.pump();

      expect(rig.ports.single.calls.last, 'pause');
      expect(find.byTooltip('Play'), findsOneWidget);
      expect(rig.budget.holds(_path), isFalse);
    });

    testWidgets('a missing file keeps the poster and explains', (tester) async {
      final rig = _Rig(files: {});
      await tester.pumpWidget(rig.host(_player()));

      await tester.tap(find.byIcon(Icons.play_arrow_rounded));
      await tester.pump();
      await tester.pump();

      expect(rig.ports, isEmpty);
      expect(find.text('poster'), findsOneWidget);
      expect(
        find.text('This video file is missing from your device.'),
        findsOneWidget,
      );
      expect(find.text('Try again'), findsNothing);
    });

    testWidgets('a decoder error offers to try again', (tester) async {
      final rig = _Rig();
      await tester.pumpWidget(rig.host(_player()));
      await tester.tap(find.byIcon(Icons.play_arrow_rounded));
      await tester.pump();
      await tester.pump();

      rig.ports.single.reportError();
      await tester.pump();

      expect(find.text('Try again'), findsOneWidget);
      expect(find.text('poster'), findsOneWidget);

      await tester.tap(find.text('Try again'));
      await tester.pump();
      await tester.pump();

      expect(rig.ports, hasLength(2));
      expect(find.byTooltip('Pause'), findsOneWidget);
    });

    testWidgets('leaving the sheet releases the decoder and the slot',
        (tester) async {
      final rig = _Rig();
      await tester.pumpWidget(rig.host(_player()));
      await tester.tap(find.byIcon(Icons.play_arrow_rounded));
      await tester.pump();
      await tester.pump();

      await tester.pumpWidget(rig.host(const SizedBox()));

      expect(rig.ports.single.disposed, isTrue);
      expect(rig.budget.activeCount, 0);
    });

    testWidgets('the picture box follows the video shape within limits',
        (tester) async {
      for (final (videoRatio, expected) in [
        (16 / 9, 16 / 9),
        (9 / 16, 9 / 16),
        (0.25, 0.5),
        (4.0, 16 / 9),
      ]) {
        final rig = _Rig(aspectRatio: videoRatio);
        await tester.pumpWidget(rig.host(const SizedBox()));
        await tester.pumpWidget(rig.host(_player()));
        await tester.tap(find.byIcon(Icons.play_arrow_rounded));
        await tester.pump();
        await tester.pump();

        final box = tester.widget<AspectRatio>(find.byType(AspectRatio).first);

        expect(box.aspectRatio, closeTo(expected, 0.0001), reason: '$videoRatio');
      }
    });
  });

  group('media detail sheet', () {
    testWidgets('a recording with a local file offers playback without '
        'opening a decoder', (tester) async {
      final rig = _Rig();
      await tester.pumpWidget(
        rig.host(
          AnchorMediaDetailSheet(
            memory: _memory(
              AnchorMediaAttachment(
                type: AnchorMediaType.arRecording,
                filePath: _path,
              ),
            ),
          ),
        ),
      );

      expect(find.byType(AnchorMediaVideoPlayer), findsOneWidget);
      expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
      expect(rig.ports, isEmpty);
    });

    testWidgets('a recording without a local file keeps the still fallback',
        (tester) async {
      final rig = _Rig();
      await tester.pumpWidget(
        rig.host(
          AnchorMediaDetailSheet(
            memory: _memory(
              AnchorMediaAttachment(type: AnchorMediaType.arRecording),
            ),
          ),
        ),
      );

      expect(find.byType(AnchorMediaVideoPlayer), findsNothing);
      expect(find.text('Screen recording clip'), findsOneWidget);
    });
  });
}

AnchorMemory _memory(AnchorMediaAttachment attachment) {
  return AnchorMemory(
    id: 'video_player_sheet',
    title: 'AR capture',
    caption: 'Recorded in the AR viewer.',
    distanceLabel: '7 m',
    capturedAgo: 'Just now',
    locationLabel: '-6.9175, 107.6191',
    latitude: -6.9175,
    longitude: 107.6191,
    reactions: 0,
    captureMetadata: const AnchorCaptureMetadata(
      altitudeMeters: 714.2,
      headingDegrees: 245,
      pitchDegrees: -2,
      rollDegrees: 0.4,
      gpsAccuracyMeters: 3.2,
      anchorType: 'Hybrid geo/orientation',
      captureSource: 'GPS + compass + gyro',
    ),
    mediaAttachment: attachment,
  );
}
