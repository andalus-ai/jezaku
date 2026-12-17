import 'package:ar_engine/ar_engine.dart';
import 'package:jezaku_ar/jezaku_ar.dart';

import 'scene_idle_motion_coordinator.dart';

/// Idle motion for the AR viewer: owns the animation player, the idle-motion
/// controller and the scene coordinator for one AR session, so the screen
/// only says "a session started", "the scene synced" and "the session ended".
///
/// Nothing moves until a scene sync reports a model that asks for it
/// (`idleMotion` metadata), so a session without such objects costs nothing
/// beyond these few objects.
class ViewerIdleMotion {
  ViewerIdleMotion({
    SceneIdleMotionCoordinator Function(
      ARController controller,
      JejakuMemoryARScene scene,
    )? coordinatorFactory,
  }) : _coordinatorFactory = coordinatorFactory ?? _defaultCoordinator;

  final SceneIdleMotionCoordinator Function(
    ARController controller,
    JejakuMemoryARScene scene,
  ) _coordinatorFactory;

  SceneIdleMotionCoordinator? _coordinator;
  bool _reducedMotion = false;
  bool _trackingStable = true;

  /// Whether a session is attached.
  bool get isAttached => _coordinator != null;

  /// Nodes that currently have idle motion requested.
  int get activeCount => _coordinator?.activeCount ?? 0;

  /// Starts serving [controller]'s session, replacing any earlier one.
  void attach(ARController controller, JejakuMemoryARScene scene) {
    detach();
    final coordinator = _coordinatorFactory(controller, scene);
    _coordinator = coordinator;
    coordinator
      ..reducedMotion = _reducedMotion
      ..trackingStable = _trackingStable;
  }

  /// The system "reduce motion" setting. Applied now and to later sessions.
  set reducedMotion(bool value) {
    _reducedMotion = value;
    _coordinator?.reducedMotion = value;
  }

  /// Whether placement is steady enough for objects to move. Applied now and
  /// to later sessions.
  set trackingStable(bool value) {
    _trackingStable = value;
    _coordinator?.trackingStable = value;
  }

  /// Passes one scene sync on; a no-op without a session.
  void onSceneSynced(JejakuMemorySceneSyncResult result) {
    _coordinator?.onSceneSynced(result);
  }

  /// Stops all motion and lets go of the session. Safe to repeat.
  void detach() {
    _coordinator?.dispose();
    _coordinator = null;
  }

  static SceneIdleMotionCoordinator _defaultCoordinator(
    ARController controller,
    JejakuMemoryARScene scene,
  ) {
    final player = ARAnimationPlayer(controller);
    final idle = ARIdleMotionController(
      player: player,
      applyNode: controller.updateNode,
    );
    return SceneIdleMotionCoordinator(
      port: _OwnedPlayerPort(ControllerIdleMotionPort(idle), player),
      restNodeFor: scene.restNodeFor,
    );
  }
}

/// A port that also disposes the animation player it runs on, since the
/// idle-motion controller never owns it.
class _OwnedPlayerPort implements IdleMotionPort {
  _OwnedPlayerPort(this._inner, this._player);

  final IdleMotionPort _inner;
  final ARAnimationPlayer _player;

  @override
  void start(ARNode rest, ARIdleMotion motion) => _inner.start(rest, motion);

  @override
  void stop(String nodeId, {bool restoreRest = true}) =>
      _inner.stop(nodeId, restoreRest: restoreRest);

  @override
  set reducedMotion(bool value) => _inner.reducedMotion = value;

  @override
  set trackingStable(bool value) => _inner.trackingStable = value;

  @override
  void dispose() {
    _inner.dispose();
    _player.dispose();
  }
}
