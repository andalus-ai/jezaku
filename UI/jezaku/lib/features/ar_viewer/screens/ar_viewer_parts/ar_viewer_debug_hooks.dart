part of '../ar_viewer_screen.dart';

/// Call sites for the opt-in AR debug log. Each method returns immediately
/// when the log is off, so the viewer pays almost nothing for them.
extension _ARViewerDebugHooks on _ARViewerScreenState {
  ARDebugLog get _debugLog => ref.read(arDebugLogProvider);

  /// Hanging-frame capture messages. Without the debug log they keep going to
  /// the console under their old `[AR_HANGING_FRAME]` prefix.
  void _logFrame(String message) {
    final log = _debugLog;
    if (log.enabled) {
      log.log('frame', message);
    } else {
      debugPrint('[AR_HANGING_FRAME] $message');
    }
  }

  void _logSessionCreated() {
    _debugLog.log(
      'session',
      ARDebugMessages.sessionCreated(
        generation: _arSessionGeneration,
        sessionStartedAt: _nativeSessionStartedAt,
      ),
    );
  }

  void _logLifecycle(AppLifecycleState state) {
    _debugLog.log('lifecycle', state.name);
  }

  void _logOriginMoved(JejakuGeoOrigin from, JejakuGeoOrigin to) {
    final log = _debugLog;
    if (!log.enabled) {
      return;
    }
    log.log('origin', ARDebugMessages.originMoved(from, to));
  }

  void _logSelection(
    List<ARMemoryProjection> all,
    List<ARMemoryProjection> selected,
  ) {
    final log = _debugLog;
    if (!log.enabled) {
      return;
    }
    final pinned = [
      for (final anchor in selected)
        if (_hasSameSessionLocalPose(anchor.memory)) anchor.memory.id,
    ];
    log.logChange(
      'selection',
      'select',
      ARDebugMessages.selection(
        focusedMemoryId: _focusedMemoryId,
        candidateCount: all.length,
        nativeIds: selected.map((a) => a.memory.id),
        pinnedIds: pinned,
      ),
    );
  }

  void _logPlanner(Map<String, ARMemorySessionPlacement> placements) {
    final log = _debugLog;
    if (log.enabled) {
      log.logChange(
        'planner',
        'planner',
        ARDebugMessages.planner(placements.keys),
      );
    }
  }

  void _logReadiness(ARSessionHealthAssessment assessment) {
    final log = _debugLog;
    if (!log.enabled) {
      return;
    }
    log.logChange(
      'readiness',
      'health',
      ARDebugMessages.readiness(
        canPlaceAnchors: assessment.readiness.canPlaceAnchors,
        issueNames: assessment.issues.map((i) => i.name),
      ),
    );
  }

  void _logSceneSync({
    required JejakuMemorySceneSyncResult scene,
    required List<AnchorMemory> memories,
    required Map<String, ARMemorySessionPlacement> sessionPlacements,
    required int tookMs,
  }) {
    final log = _debugLog;
    if (!log.enabled) {
      return;
    }
    final sources = [
      for (final memory in memories)
        ARDebugMessages.placementSource(
          memoryId: memory.id,
          hasSessionPose: _hasSameSessionLocalPose(memory),
          plannedFromGps: sessionPlacements.containsKey(memory.id),
        ),
    ];
    log.log(
      'scene',
      ARDebugMessages.sceneSync(scene: scene, sources: sources, tookMs: tookMs),
    );
  }
}
