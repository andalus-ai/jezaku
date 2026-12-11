import 'dart:convert';

import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/models/ar_memory_projection.dart';
import 'package:jejaku/features/ar_viewer/widgets/ar_anchor_bubble.dart';
import 'package:jejaku/features/ar_viewer/widgets/ar_anchor_media_plane.dart';
import 'package:jejaku/features/ar_viewer/widgets/ar_anchor_status_chip.dart';
import 'package:jejaku/features/ar_viewer/widgets/hanging_frame_aim_preview.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/services/anchor_media_resolver.dart';
import 'package:jezaku_ar/jezaku_ar.dart';
import 'package:material_ui/material_ui.dart';

ARMemoryProjection _anchor({
  String id = 'a',
  String title = 'Old town frame',
  bool isPrivate = false,
  double gpsAccuracyMeters = 3,
  bool visible = true,
  double relativeHeadingDegrees = 0,
  JejakuPlacementQuality quality = JejakuPlacementQuality.stable,
  AnchorMediaAttachment? mediaAttachment,
}) {
  final memory = AnchorMemory(
    id: id,
    title: title,
    caption: '',
    distanceLabel: '12 m',
    capturedAgo: 'today',
    locationLabel: 'Bandung',
    latitude: -6.9,
    longitude: 107.6,
    reactions: 0,
    isPrivate: isPrivate,
    mediaAttachment: mediaAttachment,
    captureMetadata: AnchorCaptureMetadata(
      altitudeMeters: 700,
      headingDegrees: 0,
      pitchDegrees: 0,
      rollDegrees: 0,
      gpsAccuracyMeters: gpsAccuracyMeters,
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
      relativeHeadingDegrees: relativeHeadingDegrees,
      relativePitchDegrees: 0,
      alignmentX: 0,
      alignmentY: 0,
      isInFront: true,
      isWithinFov: visible,
      isWithinRange: true,
      assessment: JejakuPlacementAssessment(quality: quality, score: 0.8),
    ),
  );
}

const _onePixelPng =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==';

Widget _host(Widget child) {
  return ProviderScope(
    child: MaterialApp(
      home: Scaffold(body: Center(child: child)),
    ),
  );
}

Widget _bubble(
  ARMemoryProjection anchor, {
  bool isFocused = false,
  int? stopNumber,
  List<String> wallTitles = const [],
  VoidCallback? onTap,
}) {
  return _host(
    ARAnchorBubble(
      anchor: anchor,
      isFocused: isFocused,
      stopNumber: stopNumber,
      wallTitles: wallTitles,
      onTap: onTap ?? () {},
    ),
  );
}

void main() {
  group('ARAnchorBubble', () {
    testWidgets('a bare frame shows only its status chip', (tester) async {
      await tester.pumpWidget(_bubble(_anchor()));

      expect(find.byType(ARAnchorStatusChip), findsOneWidget);
      expect(find.byType(ARAnchorMediaPlane), findsNothing);
      expect(find.text('Old town frame'), findsOneWidget);
    });

    testWidgets('a frame with media shows the media plane above the chip', (
      tester,
    ) async {
      await tester.pumpWidget(
        _bubble(
          _anchor(
            mediaAttachment: const AnchorMediaAttachment(
              type: AnchorMediaType.arSnapshot,
            ),
          ),
        ),
      );

      expect(
        find.byKey(const ValueKey('ar_anchor_media_boundary_a')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('ar_floating_anchor_a')), findsOneWidget);
      expect(find.text('AR snapshot'), findsOneWidget);
    });

    testWidgets('reports taps', (tester) async {
      var taps = 0;
      await tester.pumpWidget(_bubble(_anchor(), onTap: () => taps++));

      await tester.tap(find.byKey(const ValueKey('ar_anchor_bubble_a')));
      expect(taps, 1);
    });

    testWidgets('is announced as one button with the full description', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _bubble(_anchor(), isFocused: true, stopNumber: 3),
      );

      expect(
        find.bySemanticsLabel(RegExp('Old town frame. Trail stop 3. Currently focused')),
        findsOneWidget,
      );
      handle.dispose();
    });
  });

  group('ARAnchorMediaPlane', () {
    testWidgets('shows the placeholder when no media is stored', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          ARAnchorMediaPlane(
            anchor: _anchor(
              mediaAttachment: const AnchorMediaAttachment(
                type: AnchorMediaType.arSnapshot,
              ),
            ),
            resolvedMedia: null,
            wallTitles: const [],
            isFocused: false,
            qualityColor: Colors.green,
          ),
        ),
      );

      expect(find.byKey(const ValueKey('ar_floating_media_a')), findsOneWidget);
      expect(find.byType(Image), findsNothing);
      expect(find.byIcon(Icons.photo_outlined), findsWidgets);
    });

    testWidgets('a recording gets the video placeholder icon', (tester) async {
      const attachment = AnchorMediaAttachment(
        type: AnchorMediaType.arRecording,
      );
      await tester.pumpWidget(
        _host(
          ARAnchorMediaPlane(
            anchor: _anchor(mediaAttachment: attachment),
            resolvedMedia: null,
            wallTitles: const [],
            isFocused: false,
            qualityColor: Colors.green,
          ),
        ),
      );

      expect(find.byIcon(Icons.video_file_outlined), findsWidgets);
      expect(find.text('AR screen recording'), findsOneWidget);
    });

    testWidgets('draws the stored preview bytes when there are some', (
      tester,
    ) async {
      final attachment = AnchorMediaAttachment(
        type: AnchorMediaType.arSnapshot,
        bytes: base64Decode(_onePixelPng),
      );
      await tester.pumpWidget(
        _host(
          ARAnchorMediaPlane(
            anchor: _anchor(mediaAttachment: attachment),
            resolvedMedia: AnchorResolvedMedia(attachment: attachment),
            wallTitles: const [],
            isFocused: false,
            qualityColor: Colors.green,
          ),
        ),
      );

      expect(find.byType(Image), findsOneWidget);
    });

    testWidgets('labels the floating photo for screen readers', (tester) async {
      final handle = tester.ensureSemantics();
      final attachment = AnchorMediaAttachment(
        type: AnchorMediaType.arSnapshot,
        bytes: base64Decode(_onePixelPng),
      );
      await tester.pumpWidget(
        _host(
          ARAnchorMediaPlane(
            anchor: _anchor(mediaAttachment: attachment),
            resolvedMedia: AnchorResolvedMedia(attachment: attachment),
            wallTitles: const [],
            isFocused: false,
            qualityColor: Colors.green,
          ),
        ),
      );

      expect(
        find.bySemanticsLabel(RegExp('Photo: Old town frame')),
        findsWidgets,
      );
      handle.dispose();
    });

    testWidgets('names the first wall and counts the others', (tester) async {
      await tester.pumpWidget(
        _host(
          ARAnchorMediaPlane(
            anchor: _anchor(),
            resolvedMedia: null,
            wallTitles: const ['Gate', 'Market', 'Station'],
            isFocused: false,
            qualityColor: Colors.green,
          ),
        ),
      );

      expect(
        find.byKey(const ValueKey('ar_floating_virtual_wall_a')),
        findsOneWidget,
      );
      expect(find.text('Gate +2'), findsOneWidget);
      expect(find.text('Virtual wall'), findsOneWidget);
    });

    testWidgets('a single wall shows no count', (tester) async {
      await tester.pumpWidget(
        _host(
          ARAnchorMediaPlane(
            anchor: _anchor(),
            resolvedMedia: null,
            wallTitles: const ['Gate'],
            isFocused: false,
            qualityColor: Colors.green,
          ),
        ),
      );

      expect(find.text('Gate'), findsOneWidget);
    });

    testWidgets('the focused plane is larger than an unfocused one', (
      tester,
    ) async {
      Future<double> width(bool focused) async {
        await tester.pumpWidget(
          _host(
            ARAnchorMediaPlane(
              anchor: _anchor(),
              resolvedMedia: null,
              wallTitles: const ['Gate'],
              isFocused: focused,
              qualityColor: Colors.green,
            ),
          ),
        );
        return tester.getSize(find.byKey(const ValueKey('ar_floating_anchor_a'))).width;
      }

      expect(await width(false), 188);
      expect(await width(true), 218);
    });
  });

  group('ARAnchorStatusChip', () {
    testWidgets('shows the title and the status line', (tester) async {
      final anchor = _anchor();
      await tester.pumpWidget(
        _host(
          ARAnchorStatusChip(
            anchor: anchor,
            isFocused: false,
            stopNumber: null,
            qualityColor: Colors.green,
          ),
        ),
      );

      expect(find.text('Old town frame'), findsOneWidget);
      expect(find.text('${anchor.projection.distanceLabel} • ${anchor.projection.directionLabel} • ${anchor.memory.anchorHealthLabel}'), findsOneWidget);
      expect(find.byIcon(Icons.photo), findsOneWidget);
    });

    testWidgets('a trail stop shows its number instead of an icon', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          ARAnchorStatusChip(
            anchor: _anchor(),
            isFocused: false,
            stopNumber: 4,
            qualityColor: Colors.green,
          ),
        ),
      );

      expect(
        find.byKey(const ValueKey('ar_anchor_bubble_stop_a')),
        findsOneWidget,
      );
      expect(find.text('4'), findsOneWidget);
      expect(find.byIcon(Icons.photo), findsNothing);
    });

    testWidgets('an off-screen frame points the way to turn', (tester) async {
      await tester.pumpWidget(
        _host(
          ARAnchorStatusChip(
            anchor: _anchor(visible: false, relativeHeadingDegrees: -40),
            isFocused: false,
            stopNumber: null,
            qualityColor: Colors.green,
          ),
        ),
      );

      expect(find.byIcon(Icons.keyboard_arrow_left), findsOneWidget);
    });
  });

  group('HangingFrameAimPreview', () {
    testWidgets('shows the ghost frame and its label', (tester) async {
      await tester.pumpWidget(_host(const HangingFrameAimPreview()));

      expect(
        find.byKey(const ValueKey('ar_hanging_frame_aim_preview')),
        findsOneWidget,
      );
      expect(find.text('FRAME AIM • FLOATS IN SPACE'), findsOneWidget);
    });
  });
}
