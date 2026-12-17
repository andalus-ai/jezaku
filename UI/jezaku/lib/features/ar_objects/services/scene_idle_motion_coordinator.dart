import 'package:ar_engine/ar_engine.dart';
import 'package:jezaku_ar/jezaku_ar.dart';

import 'idle_motion_metadata.dart';

/// What the coordinator needs from an idle-motion runner. In the app this is
/// [ControllerIdleMotionPort]; tests use a recording fake.
abstract interface class IdleMotionPort {
  void start(ARNode rest, ARIdleMotion motion);
  void stop(String nodeId, {bool restoreRest = true});
  set reducedMotion(bool value);
  set trackingStable(bool value);
  void dispose();
}

/// [IdleMotionPort] backed by the engine's [ARIdleMotionController].
class ControllerIdleMotionPort implements IdleMotionPort {
  ControllerIdleMotionPort(this._controller);

  final ARIdleMotionController _controller;

  @override
  void start(ARNode rest, ARIdleMotion motion) =>
      _controller.start(rest, motion);

  @override
  void stop(String nodeId, {bool restoreRest = true}) =>
      _controller.stop(nodeId, restoreRest: restoreRest);

  @override
  set reducedMotion(bool value) => _controller.reducedMotion = value;

  @override
  set trackingStable(bool value) => _controller.trackingStable = value;

  @override
  void dispose() => _controller.dispose();
}

/// Starts and stops idle motion as the AR scene changes.
///
/// Only 3D model objects move, and only when their metadata asks for it
/// ([idleMotionFromMetadata]). A photo frame never moves, and a model that
/// says nothing stays where it was put, so nobody's object starts spinning by
/// surprise.
///
/// Feed it every scene sync with [onSceneSynced]; set [reducedMotion] from the
/// system accessibility flag and [trackingStable] from placement quality.
class SceneIdleMotionCoordinator {
  SceneIdleMotionCoordinator({
    required IdleMotionPort port,
    required ARNode? Function(JejakuPlacedMemory placed) restNodeFor,
  })  : _port = port,
        _restNodeFor = restNodeFor;

  final IdleMotionPort _port;

  /// The node as the scene builds it when nothing moves it (see
  /// `JejakuMemoryARScene.restNodeFor`); null when it cannot say.
  final ARNode? Function(JejakuPlacedMemory placed) _restNodeFor;
  final Map<String, _Active> _active = <String, _Active>{};
  bool _disposed = false;

  /// Nodes that currently have idle motion requested.
  int get activeCount => _active.length;

  bool isActive(String nodeId) => _active.containsKey(nodeId);

  set reducedMotion(bool value) {
    if (_disposed) return;
    _port.reducedMotion = value;
  }

  set trackingStable(bool value) {
    if (_disposed) return;
    _port.trackingStable = value;
  }

  /// Apply one scene sync: stop motion on removed nodes, start or change it on
  /// added and updated ones.
  void onSceneSynced(JejakuMemorySceneSyncResult result) {
    if (_disposed) return;
    for (final placed in result.removed) {
      _release(placed.nodeId, restoreRest: false);
    }
    for (final placed in result.added) {
      // A node added under an id we already move is a new node: forget the old
      // one without restoring, then treat it as fresh.
      _release(placed.nodeId, restoreRest: false);
      _sync(placed);
    }
    for (final placed in result.updated) {
      // The scene just wrote this node again (new anchor, caption, metadata),
      // so the pose and look we held are stale. Let go without restoring and
      // start again from the rest node it was rebuilt from.
      _release(placed.nodeId, restoreRest: false);
      _sync(placed);
    }
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _active.clear();
    _port.dispose();
  }

  void _sync(JejakuPlacedMemory placed) {
    final nodeId = placed.nodeId;
    final metadata = placed.memory.metadata;
    final isModel =
        JejakuMemoryModelDescriptor.tryFromMetadata(metadata) != null;
    final wanted = isModel ? idleMotionFromMetadata(metadata) : null;
    if (wanted == null) {
      return;
    }
    final rest = _restNodeFor(placed);
    if (rest == null) {
      return;
    }
    _active[nodeId] = _Active(rest, wanted);
    _port.start(rest, wanted);
  }

  void _release(String nodeId, {required bool restoreRest}) {
    if (_active.remove(nodeId) == null) return;
    _port.stop(nodeId, restoreRest: restoreRest);
  }
}

class _Active {
  const _Active(this.rest, this.motion);

  final ARNode rest;
  final ARIdleMotion motion;
}
