import 'dart:typed_data';

import 'package:ar_engine/ar_engine.dart';
import 'package:jejaku/features/frame_styles/services/frame_style_resolver.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jezaku_ar/jezaku_ar.dart';

/// How the viewer turns GPS heights into vertical placement: the part of a
/// height difference within the combined GPS height error is not believed
/// (see [ARVerticalPlacementPolicy]). Every viewer projection uses this one
/// projector so the 3D scene and the 2D overlay agree.
const JejakuGeoProjector viewerGeoProjector = JejakuGeoProjector(
  verticalPolicy: ARVerticalPlacementPolicy(),
);

const JejakuViewProjector viewerProjector = JejakuViewProjector(
  geoProjector: viewerGeoProjector,
);

extension AnchorMemoryGeoAnchor on AnchorMemory {
  JejakuGeoAnchor toJejakuGeoAnchor({
    Uint8List? mediaPreviewBytes,
    String? resolvedMediaId,
    bool includePhotoTexture = false,
    bool includeLocalAnchorPose = false,
  }) {
    final attachment = mediaAttachment;
    final canRenderPhotoTexture = attachment != null &&
        attachment.type != AnchorMediaType.arRecording &&
        attachment.type != AnchorMediaType.arModel;
    final textureBytes = canRenderPhotoTexture && includePhotoTexture
        ? mediaPreviewBytes ?? attachment.bytes
        : null;
    final mediaId = resolvedMediaId ?? attachment?.mediaId;

    return JejakuGeoAnchor(
      id: id,
      title: title,
      caption: caption,
      latitude: latitude,
      longitude: longitude,
      altitudeMeters: captureMetadata.altitudeMeters,
      headingDegrees: captureMetadata.headingDegrees,
      pitchDegrees: captureMetadata.pitchDegrees,
      rollDegrees: captureMetadata.rollDegrees,
      correctionEastMeters: captureMetadata.correctionEastMeters,
      correctionNorthMeters: captureMetadata.correctionNorthMeters,
      correctionUpMeters: captureMetadata.correctionUpMeters,
      isPrivate: isPrivate,
      metadata: <String, Object?>{
        'distanceLabel': distanceLabel,
        'capturedAgo': capturedAgo,
        'capturedAt': capturedAt?.toIso8601String(),
        'locationLabel': locationLabel,
        'gpsAccuracyMeters': captureMetadata.gpsAccuracyMeters,
        JejakuGeoAnchor.altitudeAccuracyMetadataKey:
            captureMetadata.altitudeAccuracyMeters,
        'hasManualCorrection': captureMetadata.hasManualCorrection,
        'correctionEastMeters': captureMetadata.correctionEastMeters,
        'correctionNorthMeters': captureMetadata.correctionNorthMeters,
        'correctionUpMeters': captureMetadata.correctionUpMeters,
        'anchorType': captureMetadata.anchorType,
        'captureSource': captureMetadata.captureSource,
        'localAnchorId': captureMetadata.localAnchorId,
        ...FrameStyleResolver.sceneMetadata(
          lookId: frameLookId,
          colorValue: frameColorValue,
        ),
        if (includeLocalAnchorPose && captureMetadata.localAnchorPose != null)
          'localAnchorPose': captureMetadata.localAnchorPose!.toMap(),
        'cloudAnchorId': captureMetadata.cloudAnchorId,
        'cloudAnchorExpiresAt':
            captureMetadata.cloudAnchorExpiresAt?.toIso8601String(),
        if (attachment != null) 'mediaType': attachment.type.name,
        if (mediaId != null && mediaId.trim().isNotEmpty)
          'mediaId': mediaId.trim(),
        if (attachment?.storagePath != null)
          'mediaStoragePath': attachment!.storagePath,
        if (attachment?.modelAsset != null) ...{
          'modelAsset': attachment!.modelAsset!.toMap(),
          'modelPath': attachment.modelAsset!.path,
          'modelFormat': attachment.modelAsset!.format.name,
          'modelSource': attachment.modelAsset!.source.name,
          if (attachment.modelAsset!.fallbackSizeMeters != null)
            'modelFallbackSizeMeters':
                attachment.modelAsset!.fallbackSizeMeters!.toMap(),
        },
        if (canRenderPhotoTexture) 'photoFrame': true,
        if (textureBytes != null && textureBytes.isNotEmpty) ...{
          'photoTextureBytes': textureBytes,
          'photoTextureByteLength': textureBytes.lengthInBytes,
          'photoTextureKey':
              '${mediaId?.trim().isNotEmpty == true ? mediaId!.trim() : id}:${textureBytes.lengthInBytes}',
        },
      },
    );
  }

  JejakuMemoryCloudAnchor? toJejakuCloudAnchor() {
    final localAnchorId = captureMetadata.localAnchorId;
    final cloudAnchorId = captureMetadata.cloudAnchorId;
    if (localAnchorId == null || cloudAnchorId == null) {
      return null;
    }
    return JejakuMemoryCloudAnchor(
      memoryId: id,
      localAnchorId: localAnchorId,
      cloudAnchorId: cloudAnchorId,
      expiresAt: captureMetadata.cloudAnchorExpiresAt,
    );
  }

  AnchorMemory withJejakuCloudAnchor(JejakuMemoryCloudAnchor record) {
    if (record.memoryId != id) {
      throw ArgumentError.value(
        record.memoryId,
        'record.memoryId',
        'Must match the memory id.',
      );
    }
    return copyWith(
      captureMetadata: captureMetadata.copyWith(
        localAnchorId: record.localAnchorId,
        cloudAnchorId: record.cloudAnchorId,
        cloudAnchorExpiresAt: record.expiresAt,
      ),
    );
  }
}

class ARMemoryProjection {
  const ARMemoryProjection({
    required this.memory,
    required this.projection,
    this.verticalPlacement,
  });

  final AnchorMemory memory;
  final JejakuAnchorProjection projection;

  /// How far the drawn height can be trusted (see [ARVerticalPlacementPolicy]).
  /// Null when the projector applies no vertical policy.
  final ARVerticalPlacement? verticalPlacement;
}


/// Reuses immutable geographic inputs and completed projection output while
/// the source memories and every viewer-pose input remain unchanged. This
/// avoids repeating the O(n log n) projection/sort work on unrelated rebuilds.
class ARMemoryProjectionCache {
  List<AnchorMemory> _memories = const <AnchorMemory>[];
  Map<String, AnchorMemory> _memoryById = const <String, AnchorMemory>{};
  List<JejakuGeoAnchor> _geoAnchors = const <JejakuGeoAnchor>[];
  List<ARMemoryProjection>? _lastProjection;
  ({
    double latitude,
    double longitude,
    double altitudeMeters,
    double? altitudeAccuracyMeters,
    double headingDegrees,
    double pitchDegrees,
    double horizontalFovDegrees,
    double verticalFovDegrees,
    double maxDistanceMeters,
  })? _lastPoseKey;
  JejakuViewProjector? _lastProjector;
  bool _lastOnlyInRange = true;
  bool _hasSnapshot = false;

  ({Map<String, AnchorMemory> memoryById, List<JejakuGeoAnchor> geoAnchors})
      resolve(Iterable<AnchorMemory> memories) {
    final nextMemories = memories.toList(growable: false);
    var unchanged = _hasSnapshot && nextMemories.length == _memories.length;
    if (unchanged) {
      for (var index = 0; index < nextMemories.length; index++) {
        if (!identical(nextMemories[index], _memories[index])) {
          unchanged = false;
          break;
        }
      }
    }

    if (!unchanged) {
      final memoryById = <String, AnchorMemory>{};
      final geoAnchors = <JejakuGeoAnchor>[];
      for (final memory in nextMemories) {
        memoryById[memory.id] = memory;
        geoAnchors.add(memory.toJejakuGeoAnchor());
      }
      _memories = nextMemories;
      _memoryById = memoryById;
      _geoAnchors = geoAnchors;
      _lastProjection = null;
      _lastPoseKey = null;
      _lastProjector = null;
      _hasSnapshot = true;
    }

    return (memoryById: _memoryById, geoAnchors: _geoAnchors);
  }

  /// Reuses completed projection output across unrelated widget rebuilds.
  List<ARMemoryProjection> project({
    required JejakuViewerPose viewerPose,
    required JejakuViewProjector projector,
    required bool onlyInRange,
  }) {
    final origin = viewerPose.origin;
    final poseKey = (
      latitude: origin.latitude,
      longitude: origin.longitude,
      altitudeMeters: origin.altitudeMeters,
      altitudeAccuracyMeters: origin.altitudeAccuracyMeters,
      headingDegrees: viewerPose.headingDegrees,
      pitchDegrees: viewerPose.pitchDegrees,
      horizontalFovDegrees: viewerPose.horizontalFovDegrees,
      verticalFovDegrees: viewerPose.verticalFovDegrees,
      maxDistanceMeters: viewerPose.maxDistanceMeters,
    );
    final cached = _lastProjection;
    if (cached != null &&
        _lastPoseKey == poseKey &&
        identical(_lastProjector, projector) &&
        _lastOnlyInRange == onlyInRange) {
      return cached;
    }

    final projections = projector.projectAnchors(
      viewerPose: viewerPose,
      anchors: _geoAnchors,
      onlyInRange: onlyInRange,
    );
    final result = <ARMemoryProjection>[
      for (final projection in projections)
        ARMemoryProjection(
          memory: _memoryById[projection.anchor.id]!,
          projection: projection,
          verticalPlacement: projector.geoProjector.verticalPlacement(
            origin: viewerPose.origin,
            anchor: projection.anchor,
          ),
        ),
    ];
    _lastProjection = result;
    _lastPoseKey = poseKey;
    _lastProjector = projector;
    _lastOnlyInRange = onlyInRange;
    return result;
  }

  void clear() {
    _memories = const <AnchorMemory>[];
    _memoryById = const <String, AnchorMemory>{};
    _geoAnchors = const <JejakuGeoAnchor>[];
    _lastProjection = null;
    _lastPoseKey = null;
    _lastProjector = null;
    _hasSnapshot = false;
  }
}

({Map<String, AnchorMemory> memoryById, List<JejakuGeoAnchor> geoAnchors})
    _buildProjectionInputs(Iterable<AnchorMemory> memories) {
  final memoryById = <String, AnchorMemory>{};
  final geoAnchors = <JejakuGeoAnchor>[];
  for (final memory in memories) {
    memoryById[memory.id] = memory;
    geoAnchors.add(memory.toJejakuGeoAnchor());
  }
  return (memoryById: memoryById, geoAnchors: geoAnchors);
}

List<ARMemoryProjection> projectAnchorMemories({
  required Iterable<AnchorMemory> memories,
  required JejakuViewerPose viewerPose,
  JejakuViewProjector projector = viewerProjector,
  bool onlyInRange = true,
  ARMemoryProjectionCache? cache,
}) {
  if (cache != null) {
    cache.resolve(memories);
    return cache.project(
      viewerPose: viewerPose,
      projector: projector,
      onlyInRange: onlyInRange,
    );
  }

  final inputs = _buildProjectionInputs(memories);
  final projections = projector.projectAnchors(
    viewerPose: viewerPose,
    anchors: inputs.geoAnchors,
    onlyInRange: onlyInRange,
  );
  return [
    for (final projection in projections)
      ARMemoryProjection(
        memory: inputs.memoryById[projection.anchor.id]!,
        projection: projection,
        verticalPlacement: projector.geoProjector.verticalPlacement(
          origin: viewerPose.origin,
          anchor: projection.anchor,
        ),
      ),
  ];
}
