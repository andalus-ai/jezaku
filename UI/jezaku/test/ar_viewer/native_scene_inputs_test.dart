import 'dart:typed_data';

import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/models/ar_memory_projection.dart';
import 'package:jejaku/features/ar_viewer/services/native_scene_inputs.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/services/anchor_media_resolver.dart';
import 'package:jezaku_ar/jezaku_ar.dart';

AnchorMemory _memory(String id, {AnchorMediaAttachment? media}) {
  return AnchorMemory(
    id: id,
    title: id,
    caption: '',
    distanceLabel: '',
    capturedAgo: '',
    locationLabel: '',
    latitude: -6.9175,
    longitude: 107.6191,
    reactions: 0,
    captureMetadata: const AnchorCaptureMetadata(
      altitudeMeters: 0,
      headingDegrees: 0,
      pitchDegrees: 0,
      rollDegrees: 0,
      gpsAccuracyMeters: 3,
      anchorType: 'geospatial',
      captureSource: 'device',
    ),
    mediaAttachment: media,
  );
}

AnchorResolvedMedia? Function(AnchorMemory) _resolverFor(
  Map<String, AnchorMediaAttachment> byId,
) {
  return (memory) {
    final attachment = byId[memory.id];
    return attachment == null
        ? null
        : AnchorResolvedMedia(attachment: attachment);
  };
}

ARSessionReadiness _readiness({required bool canPlaceAnchors}) {
  return ARSessionReadiness(
    level: canPlaceAnchors
        ? ARSessionReadinessLevel.ready
        : ARSessionReadinessLevel.limited,
    label: 'label',
    detailLabel: 'detail',
    canPlaceAnchors: canPlaceAnchors,
    canCaptureSnapshot: true,
    canRecord: true,
  );
}

void main() {
  final memories = [_memory('a'), _memory('b'), _memory('c'), _memory('d')];

  group('previewBytesByMemoryId', () {
    test('keeps only memories whose media has non-empty preview bytes', () {
      final resolve = _resolverFor({
        'a': AnchorMediaAttachment(
          type: AnchorMediaType.cameraPhoto,
          bytes: Uint8List.fromList([1, 2, 3]),
        ),
        'b': AnchorMediaAttachment(
          type: AnchorMediaType.cameraPhoto,
          bytes: Uint8List(0),
        ),
        // Recordings and models are never previewed as images.
        'c': AnchorMediaAttachment(
          type: AnchorMediaType.arRecording,
          bytes: Uint8List.fromList([9]),
        ),
      });

      final result = NativeSceneInputs.previewBytesByMemoryId(memories, resolve);

      expect(result.keys, ['a']);
      expect(result['a'], [1, 2, 3]);
    });

    test('is unmodifiable and empty when nothing resolves', () {
      final result = NativeSceneInputs.previewBytesByMemoryId(
        memories,
        (_) => null,
      );

      expect(result, isEmpty);
      expect(() => result['x'] = Uint8List(1), throwsUnsupportedError);
    });
  });

  group('mediaIdsByMemoryId', () {
    test('trims ids and drops blank or missing ones', () {
      final resolve = _resolverFor({
        'a': const AnchorMediaAttachment(
          type: AnchorMediaType.cameraPhoto,
          mediaId: '  media-a ',
        ),
        'b': const AnchorMediaAttachment(
          type: AnchorMediaType.cameraPhoto,
          mediaId: '   ',
        ),
        'c': const AnchorMediaAttachment(type: AnchorMediaType.cameraPhoto),
      });

      final result = NativeSceneInputs.mediaIdsByMemoryId(memories, resolve);

      expect(result, {'a': 'media-a'});
    });

    test('is unmodifiable', () {
      final result = NativeSceneInputs.mediaIdsByMemoryId(
        memories,
        (_) => null,
      );

      expect(() => result['x'] = 'y', throwsUnsupportedError);
    });
  });

  group('placementCandidates', () {
    final projections = projectAnchorMemories(
      memories: [_memory('a'), _memory('b')],
      viewerPose: const JejakuViewerPose(
        origin: JejakuGeoOrigin(latitude: -6.9175, longitude: 107.6191),
      ),
      onlyInRange: false,
    );

    test('maps every projection and marks session-captured memories', () {
      final result = NativeSceneInputs.placementCandidates(
        projections,
        capturedThisSession: (memory) => memory.id == 'b',
      );

      expect(result, hasLength(2));
      for (var i = 0; i < result.length; i++) {
        final source = projections[i];
        expect(result[i].memoryId, source.memory.id);
        expect(result[i].isInFront, source.projection.isInFront);
        expect(result[i].distanceMeters, source.projection.distanceMeters);
        expect(
          result[i].relativeHeadingDegrees,
          source.projection.relativeHeadingDegrees,
        );
        expect(result[i].capturedThisSession, source.memory.id == 'b');
      }
    });

    test('no projections means no candidates', () {
      expect(
        NativeSceneInputs.placementCandidates(
          const [],
          capturedThisSession: (_) => true,
        ),
        isEmpty,
      );
    });
  });

  group('deferringReadiness', () {
    test('unknown readiness does not defer', () {
      expect(NativeSceneInputs.deferringReadiness(null), isNull);
    });

    test('a session that can place anchors does not defer', () {
      expect(
        NativeSceneInputs.deferringReadiness(
          _readiness(canPlaceAnchors: true),
        ),
        isNull,
      );
    });

    test('a session that cannot place anchors is handed back', () {
      final readiness = _readiness(canPlaceAnchors: false);

      expect(NativeSceneInputs.deferringReadiness(readiness), same(readiness));
    });
  });
}
