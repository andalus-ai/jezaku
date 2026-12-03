import 'dart:typed_data';

import 'package:ar_engine/ar_engine.dart';
import 'package:jejaku/features/ar_viewer/models/ar_memory_scene_diagnostics.dart';
import 'package:jejaku/features/ar_viewer/services/ar_memory_cloud_anchor_hosting_service.dart';
import 'package:jejaku/features/ar_viewer/services/ar_memory_scene_sync_service.dart';
import 'package:jejaku/features/ar_viewer/services/cloud_anchor_host_coordinator.dart';
import 'package:jejaku/features/ar_viewer/services/cloud_anchor_scheduler.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jezaku_ar/jezaku_ar.dart';

/// Everything one native scene sync needs, captured when the sync starts so
/// the pass works on one consistent snapshot of the viewer.
class NativeSceneSyncRequest {
  const NativeSceneSyncRequest({
    required this.scene,
    required this.memories,
    required this.origin,
    required this.mediaPreviewBytesByMemoryId,
    required this.mediaIdsByMemoryId,
    required this.sessionPlacementsByMemoryId,
    required this.nativeSessionStartedAt,
    this.cloudAnchorManager,
    this.placementReadiness,
    this.modelPreflight,
  });

  final JejakuMemoryARScene scene;
  final List<AnchorMemory> memories;
  final JejakuGeoOrigin origin;
  final Map<String, Uint8List> mediaPreviewBytesByMemoryId;
  final Map<String, String> mediaIdsByMemoryId;
  final Map<String, ARMemorySessionPlacement> sessionPlacementsByMemoryId;
  final DateTime nativeSessionStartedAt;

  /// The manager to resolve stored cloud anchors with, or null when cloud
  /// anchors are off for this session.
  final JejakuMemoryCloudAnchorManager? cloudAnchorManager;
  final ARSessionReadiness? placementReadiness;
  final JejakuMemoryModelCachePreflight? modelPreflight;
}

/// Runs one native scene sync end to end: push the snapshot to the scene, host
/// the cloud anchors of the placed frames, schedule a retry for the ones that
/// failed, and report diagnostics.
///
/// It owns the order of those steps and the "is this still the same scene"
/// checks between them, and nothing about widgets or providers: the screen
/// supplies the live state through callbacks and receives results through the
/// `on…` sinks. [NativeSceneSyncLoop] decides *when* to run it.
class NativeSceneSyncRunner {
  NativeSceneSyncRunner({
    required this.syncService,
    required this.hostingService,
    required this.hostCoordinator,
    required this.scheduler,
    required this.diagnosticsSessionId,
    required this.diagnosticsSessionStartedAt,
    required this.isCurrentScene,
    required this.cloudAnchorsEnabled,
    required this.cloudAnchorManager,
    required this.unsupportedSessionFeatureKeys,
    required this.onSynced,
    required this.onHostedRecords,
    required this.publishDiagnostics,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final ARMemorySceneSyncService syncService;
  final ARMemoryCloudAnchorHostingService hostingService;
  final CloudAnchorHostCoordinator hostCoordinator;
  final CloudAnchorScheduler scheduler;
  final String diagnosticsSessionId;
  final DateTime diagnosticsSessionStartedAt;

  /// Whether the owner is alive and [scene] is still the scene it syncs into.
  final bool Function(JejakuMemoryARScene scene) isCurrentScene;

  /// Read after the scene was synced, because it can change meanwhile.
  final bool Function() cloudAnchorsEnabled;
  final JejakuMemoryCloudAnchorManager? Function() cloudAnchorManager;
  final Set<String> Function() unsupportedSessionFeatureKeys;

  /// Called once the scene accepted the snapshot, before hosting starts.
  final void Function(
    NativeSceneSyncRequest request,
    JejakuMemorySceneSyncResult scene,
    int tookMs,
  ) onSynced;

  /// Called with the cloud anchors that were hosted, to be stored.
  final void Function(List<JejakuMemoryCloudAnchor> records) onHostedRecords;

  final void Function(ARMemorySceneDiagnostics diagnostics) publishDiagnostics;
  final DateTime Function() _now;

  /// Pushes one snapshot to the native scene. Returns `false` when the screen
  /// went away or the scene was replaced mid-flight, in which case nothing
  /// further is hosted, scheduled or published.
  Future<bool> run(NativeSceneSyncRequest request) async {
    final scene = request.scene;
    final timer = Stopwatch()..start();
    final outcome = await syncService.sync(
      scene: scene,
      origin: request.origin,
      memories: request.memories,
      cloudAnchorManager: request.cloudAnchorManager,
      placementReadiness: request.placementReadiness,
      mediaPreviewBytesByMemoryId: request.mediaPreviewBytesByMemoryId,
      mediaIdsByMemoryId: request.mediaIdsByMemoryId,
      sessionPlacementsByMemoryId: request.sessionPlacementsByMemoryId,
      modelPreflight: request.modelPreflight,
      nativeSessionStartedAt: request.nativeSessionStartedAt,
    );
    onSynced(request, outcome.scene, timer.elapsedMilliseconds);
    if (!isCurrentScene(scene)) {
      return false;
    }

    final hostingResult = await _hostCloudAnchors(
      sceneResult: outcome.scene,
      memories: request.memories,
    );
    if (!isCurrentScene(scene)) {
      return false;
    }

    final deferred = outcome.scene.isPlacementDeferred;
    final retryDecision = deferred
        ? null
        : scheduler.scheduleRetry({
            ...outcome.cloudAnchors.unresolvedMemoryIds,
            ...hostingResult.failedMemoryIds,
          });
    if (deferred) {
      scheduler.cancelRetry();
    }
    publishDiagnostics(
      ARMemorySceneDiagnostics.fromSync(
        sessionId: diagnosticsSessionId,
        scene: outcome.scene,
        memories: request.memories,
        resolution: outcome.cloudAnchors,
        hosting: hostingResult,
        modelPreflight: outcome.modelPreflight,
        cloudAnchorsEnabled: cloudAnchorsEnabled(),
        syncedAt: _now(),
        nextCloudAnchorRetryDelay: retryDecision?.delay,
        cloudAnchorRetryAttempt: scheduler.retryState.attempt,
        nextCloudAnchorMaintenanceAt: scheduler.maintenanceCheckAt,
        sessionStartedAt: diagnosticsSessionStartedAt,
        unsupportedSessionFeatureKeys: unsupportedSessionFeatureKeys(),
      ),
    );
    return true;
  }

  Future<ARMemoryCloudAnchorHostingResult> _hostCloudAnchors({
    required JejakuMemorySceneSyncResult sceneResult,
    required List<AnchorMemory> memories,
  }) async {
    final manager = cloudAnchorManager();
    if (sceneResult.isPlacementDeferred ||
        !cloudAnchorsEnabled() ||
        manager == null) {
      return const ARMemoryCloudAnchorHostingResult();
    }
    return hostCoordinator.host(
      active: sceneResult.active,
      hostCall: (hostable) => hostingService.hostMissingCloudAnchorsWithReport(
        manager: manager,
        memories: memories,
        placedMemories: hostable,
      ),
      onRecords: onHostedRecords,
    );
  }
}
