import 'dart:typed_data';

import 'package:ar_engine/ar_engine.dart';
import 'package:jejaku/features/ar_viewer/models/ar_memory_projection.dart';
import 'package:jejaku/features/ar_viewer/services/native_session_placement_planner.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/services/anchor_media_resolver.dart';

/// Derives the plain inputs a native scene sync needs from the viewer's
/// memories and projections. Pure: anything that needs Riverpod or widget
/// state (resolving media, "captured this session") is passed in, so the
/// screen only wires it and these rules can be tested without a widget tree.
abstract final class NativeSceneInputs {
  /// Preview image bytes for the memories that have a non-empty one, keyed by
  /// memory id. [resolve] returns a memory's resolved media, or null.
  static Map<String, Uint8List> previewBytesByMemoryId(
    Iterable<AnchorMemory> memories,
    AnchorResolvedMedia? Function(AnchorMemory memory) resolve,
  ) {
    final result = <String, Uint8List>{};
    for (final memory in memories) {
      final previewBytes = resolve(memory)?.previewBytes;
      if (previewBytes != null && previewBytes.isNotEmpty) {
        result[memory.id] = previewBytes;
      }
    }
    return Map<String, Uint8List>.unmodifiable(result);
  }

  /// Stored media ids (trimmed, non-empty) keyed by memory id.
  static Map<String, String> mediaIdsByMemoryId(
    Iterable<AnchorMemory> memories,
    AnchorResolvedMedia? Function(AnchorMemory memory) resolve,
  ) {
    final result = <String, String>{};
    for (final memory in memories) {
      final mediaId = resolve(memory)?.mediaId?.trim();
      if (mediaId != null && mediaId.isNotEmpty) {
        result[memory.id] = mediaId;
      }
    }
    return Map<String, String>.unmodifiable(result);
  }

  /// One placement candidate per projection, in order.
  /// [capturedThisSession] says whether a memory already has a pose from the
  /// current AR session.
  static List<PlacementCandidate> placementCandidates(
    Iterable<ARMemoryProjection> projections, {
    required bool Function(AnchorMemory memory) capturedThisSession,
  }) {
    return [
      for (final projected in projections)
        PlacementCandidate(
          memoryId: projected.memory.id,
          isInFront: projected.projection.isInFront,
          relativeHeadingDegrees: projected.projection.relativeHeadingDegrees,
          relativePitchDegrees: projected.projection.relativePitchDegrees,
          distanceMeters: projected.projection.distanceMeters,
          horizontalDistanceMeters:
              projected.projection.horizontalDistanceMeters,
          capturedThisSession: capturedThisSession(projected.memory),
        ),
    ];
  }

  /// The readiness to hand the sync when it should defer placement: null while
  /// unknown or when anchors can already be placed, otherwise the readiness
  /// that says why they cannot.
  static ARSessionReadiness? deferringReadiness(ARSessionReadiness? readiness) {
    if (readiness == null || readiness.canPlaceAnchors) {
      return null;
    }
    return readiness;
  }
}
