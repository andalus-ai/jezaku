part of '../ar_viewer_screen.dart';

/// Moves AR objects that ask to move: the viewer's side of idle motion.
extension _ARViewerIdleMotion on _ARViewerScreenState {
  /// Called after every native scene sync: logs it for the debug log and lets
  /// models with `idleMotion` metadata start, change or stop moving.
  void _onNativeSceneSynced(
    NativeSceneSyncRequest request,
    JejakuMemorySceneSyncResult scene,
    int tookMs,
  ) {
    _logSceneSync(
      scene: scene,
      memories: request.memories,
      sessionPlacements: request.sessionPlacementsByMemoryId,
      tookMs: tookMs,
    );
    _syncIdleMotion(request.scene, scene);
  }

  void _syncIdleMotion(
    JejakuMemoryARScene scene,
    JejakuMemorySceneSyncResult result,
  ) {
    final controller = _arController;
    if (controller == null || !mounted) {
      return;
    }
    if (!_idleMotion.isAttached) {
      _idleMotion.attach(controller, scene);
    }
    // Read at each sync, so a change shows up on the next one.
    _idleMotion.reducedMotion = MediaQuery.disableAnimationsOf(context);
    _idleMotion.trackingStable = _nativeMemoryPlacementAllowed;
    _idleMotion.onSceneSynced(result);
  }
}
