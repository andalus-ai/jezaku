import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/models/ar_memory_projection.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_overlay_plan.dart';
import 'package:jejaku/features/ar_viewer/services/ar_overlay_layout.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jezaku_ar/jezaku_ar.dart';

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

List<String> _ids(AROverlayPlan plan) => [
      for (final placement in plan.placements) placement.item.memory.id,
    ];

void main() {
  test('no anchors means no cards', () {
    final plan = AROverlayPlan.of(
      const [],
      focusedMemoryId: null,
      nativelyPlacedIds: const {},
    );

    expect(plan.placements, isEmpty);
    expect(plan.candidateCount, 0);
    expect(plan.visibleCount, 0);
    expect(plan.renderedCount, 0);
  });

  test('draws the nearest visible frames first, at most three', () {
    final plan = AROverlayPlan.of(
      [
        _anchor('far', distance: 80),
        _anchor('mid', distance: 30),
        _anchor('near', distance: 5),
        _anchor('mid2', distance: 40),
      ],
      focusedMemoryId: null,
      nativelyPlacedIds: const {},
    );

    expect(_ids(plan), ['near', 'mid', 'mid2']);
    expect(plan.candidateCount, 4);
    expect(plan.visibleCount, 4);
    expect(plan.renderedCount, 3);
  });

  test('skips off-screen frames but counts them as candidates', () {
    final plan = AROverlayPlan.of(
      [_anchor('behind', visible: false), _anchor('ahead')],
      focusedMemoryId: null,
      nativelyPlacedIds: const {},
    );

    expect(_ids(plan), ['ahead']);
    expect(plan.candidateCount, 2);
    expect(plan.visibleCount, 1);
  });

  test('the focused frame leads and stays reachable off-screen', () {
    final plan = AROverlayPlan.of(
      [_anchor('near', distance: 2), _anchor('target', visible: false)],
      focusedMemoryId: 'target',
      nativelyPlacedIds: const {},
    );

    expect(_ids(plan), ['target', 'near']);
    expect(plan.placements.first.isFocused, isTrue);
    expect(
      plan.placements.first.alignment,
      AROverlayLayout.focusedAlignment,
    );
    expect(plan.placements.last.isFocused, isFalse);
  });

  test('frames the native scene already placed get no card', () {
    final plan = AROverlayPlan.of(
      [_anchor('native', distance: 1), _anchor('fallback', distance: 9)],
      focusedMemoryId: null,
      nativelyPlacedIds: const {'native'},
    );

    expect(_ids(plan), ['fallback']);
    expect(plan.candidateCount, 2);
    expect(plan.visibleCount, 2);
  });

  test('cards that would overlap are moved apart', () {
    final plan = AROverlayPlan.of(
      [_anchor('a', distance: 5), _anchor('b', distance: 6)],
      focusedMemoryId: null,
      nativelyPlacedIds: const {},
    );

    expect(plan.placements.first.alignment.y, 0);
    expect(plan.placements.last.alignment.y, isNot(0));
  });
}
