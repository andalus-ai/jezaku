import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/models/ar_memory_projection.dart';
import 'package:jejaku/features/ar_viewer/services/ar_overlay_layout.dart';
import 'package:jejaku/features/ar_viewer/widgets/ar_anchor_bubble.dart';
import 'package:jejaku/features/ar_viewer/widgets/ar_anchor_overlay_card.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jezaku_ar/jezaku_ar.dart';
import 'package:material_ui/material_ui.dart';

ARMemoryProjection _anchor(
  String id, {
  double distance = 12,
  bool visible = true,
  double alignmentX = 0,
  double alignmentY = 0,
}) {
  final memory = AnchorMemory(
    id: id,
    title: 'Frame $id',
    caption: '',
    distanceLabel: '12 m',
    capturedAgo: 'today',
    locationLabel: 'Bandung',
    latitude: -6.9,
    longitude: 107.6,
    reactions: 0,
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
      localPosition: ARVector3(0, 0, -distance),
      distanceMeters: distance,
      horizontalDistanceMeters: distance,
      bearingDegrees: 0,
      relativeHeadingDegrees: 0,
      relativePitchDegrees: 0,
      alignmentX: alignmentX,
      alignmentY: alignmentY,
      isInFront: true,
      isWithinFov: visible,
      isWithinRange: true,
      assessment: const JejakuPlacementAssessment(
        quality: JejakuPlacementQuality.stable,
        score: 0.8,
      ),
    ),
  );
}

Widget _host(Widget card) {
  return ProviderScope(
    child: MaterialApp(
      home: Scaffold(body: SizedBox.expand(child: card)),
    ),
  );
}

AROverlayPlacement<ARMemoryProjection> _placement(
  ARMemoryProjection anchor, {
  Alignment alignment = Alignment.center,
  bool isFocused = false,
}) {
  return AROverlayPlacement(
    item: anchor,
    alignment: alignment,
    isFocused: isFocused,
  );
}

void main() {
  testWidgets('draws the frame bubble at the chosen alignment', (tester) async {
    await tester.pumpWidget(
      _host(
        ARAnchorOverlayCard(
          placement: _placement(
            _anchor('a'),
            alignment: const Alignment(0.5, -0.5),
          ),
          stopNumber: 2,
          wallTitles: const ['Cafe'],
          onTap: () {},
        ),
      ),
    );

    final align = tester.widget<Align>(find.byType(Align).first);
    expect(align.alignment, const Alignment(0.5, -0.5));
    final bubble = tester.widget<ARAnchorBubble>(find.byType(ARAnchorBubble));
    expect(bubble.stopNumber, 2);
    expect(bubble.wallTitles, ['Cafe']);
    expect(bubble.isFocused, isFalse);
  });

  testWidgets('a focused card is fully opaque and natural size', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        ARAnchorOverlayCard(
          placement: _placement(
            _anchor('a', distance: 200),
            isFocused: true,
          ),
          stopNumber: null,
          wallTitles: const [],
          onTap: () {},
        ),
      ),
    );

    final opacity = tester.widget<Opacity>(find.byType(Opacity).first);
    final scale = tester.widget<Transform>(find.byType(Transform).first);
    expect(opacity.opacity, 1.0);
    expect(scale.transform.getMaxScaleOnAxis(), closeTo(1.0, 1e-9));
  });

  testWidgets('a distant card fades and shrinks with its projection', (
    tester,
  ) async {
    final anchor = _anchor('a', distance: 200);
    await tester.pumpWidget(
      _host(
        ARAnchorOverlayCard(
          placement: _placement(anchor),
          stopNumber: null,
          wallTitles: const [],
          onTap: () {},
        ),
      ),
    );

    final opacity = tester.widget<Opacity>(find.byType(Opacity).first);
    final scale = tester.widget<Transform>(find.byType(Transform).first);
    expect(
      opacity.opacity,
      AROverlayLayout.opacity(
        isFocused: false,
        projected: anchor.projection.opacity,
      ),
    );
    expect(opacity.opacity, lessThan(1.0));
    expect(
      scale.transform.getMaxScaleOnAxis(),
      closeTo(anchor.projection.scale, 1e-9),
    );
  });

  testWidgets('tapping the card calls onTap', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _host(
        ARAnchorOverlayCard(
          placement: _placement(_anchor('a')),
          stopNumber: null,
          wallTitles: const [],
          onTap: () => taps++,
        ),
      ),
    );

    await tester.tap(find.byType(ARAnchorBubble));

    expect(taps, 1);
  });
}
