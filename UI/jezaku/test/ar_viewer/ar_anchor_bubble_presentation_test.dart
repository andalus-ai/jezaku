import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/models/ar_memory_projection.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_anchor_bubble_presentation.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_placement_quality_color.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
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

void main() {
  group('anchorBubbleQualityColor', () {
    test('uses the placement quality colour for a well-placed frame', () {
      final anchor = _anchor(quality: JejakuPlacementQuality.usable);

      expect(
        anchorBubbleQualityColor(anchor),
        arPlacementQualityColor(JejakuPlacementQuality.usable),
      );
    });

    test('flags a frame that needs calibration in red', () {
      expect(
        anchorBubbleQualityColor(_anchor(gpsAccuracyMeters: 20)),
        Colors.redAccent.shade100,
      );
    });
  });

  group('anchorShowsMediaPlane / anchorMediaCaption', () {
    test('a bare frame only gets the status chip', () {
      final memory = _anchor().memory;

      expect(anchorShowsMediaPlane(memory, const []), isFalse);
      expect(anchorMediaCaption(null, const []), 'AR memory');
    });

    test('a frame on a wall gets a plane captioned as the wall', () {
      final memory = _anchor().memory;

      expect(anchorShowsMediaPlane(memory, const ['Gate']), isTrue);
      expect(anchorMediaCaption(null, const ['Gate']), 'Virtual wall');
    });

    test('a frame with media is captioned by the media type', () {
      const attachment = AnchorMediaAttachment(type: AnchorMediaType.arSnapshot);
      final memory = _anchor(mediaAttachment: attachment).memory;

      expect(anchorShowsMediaPlane(memory, const []), isTrue);
      expect(anchorMediaCaption(attachment, const ['Gate']), 'AR snapshot');
    });
  });

  group('anchorBubbleSemanticLabel', () {
    test('describes a focused, visible trail stop', () {
      final anchor = _anchor();
      final label = anchorBubbleSemanticLabel(
        anchor,
        isFocused: true,
        stopNumber: 2,
      );

      expect(label, startsWith('Old town frame. Trail stop 2. '));
      expect(label, contains('Currently focused'));
      expect(label, contains('Visible in camera view'));
      expect(
        label,
        contains(
          '${anchor.projection.distanceLabel}, '
          '${anchor.projection.directionLabel}',
        ),
      );
      expect(label, contains('Anchor health: ${anchor.memory.anchorHealthLabel}'));
      expect(label, isNot(contains('Needs calibration review')));
      expect(label, isNot(contains('Private anchor')));
    });

    test('leaves out the trail stop and adds the warnings when they apply', () {
      final label = anchorBubbleSemanticLabel(
        _anchor(isPrivate: true, gpsAccuracyMeters: 20, visible: false),
        isFocused: false,
        stopNumber: null,
      );

      expect(label, isNot(contains('Trail stop')));
      expect(label, contains('Not focused'));
      expect(label, contains('Outside camera view'));
      expect(label, endsWith('Needs calibration review. Private anchor'));
    });
  });

  group('anchorStatusIcon', () {
    test('focus beats everything', () {
      expect(
        anchorStatusIcon(_anchor(gpsAccuracyMeters: 20), isFocused: true),
        Icons.center_focus_strong,
      );
    });

    test('calibration warning beats visibility', () {
      expect(
        anchorStatusIcon(_anchor(gpsAccuracyMeters: 20), isFocused: false),
        Icons.warning_amber,
      );
    });

    test('a visible frame shows a photo', () {
      expect(anchorStatusIcon(_anchor(), isFocused: false), Icons.photo);
    });

    test('an off-screen frame points the way to turn', () {
      expect(
        anchorStatusIcon(
          _anchor(visible: false, relativeHeadingDegrees: 40),
          isFocused: false,
        ),
        Icons.keyboard_arrow_right,
      );
      expect(
        anchorStatusIcon(
          _anchor(visible: false, relativeHeadingDegrees: -40),
          isFocused: false,
        ),
        Icons.keyboard_arrow_left,
      );
    });
  });

  test('anchorStatusLine joins distance, direction and health', () {
    final anchor = _anchor();

    expect(
      anchorStatusLine(anchor),
      '${anchor.projection.distanceLabel} • '
      '${anchor.projection.directionLabel} • '
      '${anchor.memory.anchorHealthLabel}',
    );
  });
}
