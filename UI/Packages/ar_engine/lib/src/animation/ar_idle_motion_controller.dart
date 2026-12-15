import 'dart:async';

import '../ar_node.dart';
import 'ar_animation.dart';
import 'ar_idle_motion.dart';

/// Runs idle motion for any number of nodes and keeps it polite.
///
/// - **Reduced motion:** while [reducedMotion] is true nothing moves and every
///   node sits at its rest pose. Turning it off again restarts the motions that
///   were asked for, so the system setting can change at any time.
/// - **Tracking loss:** while [trackingStable] is false running motions pause
///   in place, because an object that keeps moving while its anchor is
///   unreliable looks like it is sliding. They resume when tracking recovers.
///
/// The controller never owns the [ARAnimationPlayer]; the caller creates and
/// disposes it. [applyNode] pushes a node into the scene (usually
/// `ARController.updateNode`) and is only used to put a node back at rest.
class ARIdleMotionController {
  ARIdleMotionController({
    required ARAnimationPlayer player,
    required Future<void> Function(ARNode node) applyNode,
  })  : _player = player,
        _applyNode = applyNode;

  final ARAnimationPlayer _player;
  final Future<void> Function(ARNode node) _applyNode;
  final Map<String, _Entry> _entries = <String, _Entry>{};

  bool _reducedMotion = false;
  bool _trackingStable = true;
  bool _disposed = false;

  bool get reducedMotion => _reducedMotion;
  bool get trackingStable => _trackingStable;

  /// Nodes that have idle motion requested, running or not.
  int get requestedCount => _entries.length;

  /// Whether [nodeId] is currently animating (requested, allowed, not paused).
  bool isMoving(String nodeId) {
    final entry = _entries[nodeId];
    if (entry == null || !entry.running || _player.isDisposed) return false;
    return !_player.isPaused(entry.animationId);
  }

  /// Ask for [motion] on [rest]. Replaces any motion the node already had.
  ///
  /// With reduced motion on, the request is remembered and nothing moves.
  void start(ARNode rest, ARIdleMotion motion) {
    _ensureActive();
    stop(rest.id);
    final entry = _Entry(rest, motion);
    _entries[rest.id] = entry;
    if (!_reducedMotion) _run(entry);
  }

  /// Stop the motion on [nodeId].
  ///
  /// The animated channel is put back at rest unless [restoreRest] is false.
  /// Pass false when the node is gone or was just replaced by the scene, so
  /// the old rest pose is not pushed over the new one.
  void stop(String nodeId, {bool restoreRest = true}) {
    final entry = _entries.remove(nodeId);
    if (entry == null) return;
    _halt(entry, restoreRest: restoreRest);
  }

  /// Set the system reduced-motion preference.
  set reducedMotion(bool value) {
    _ensureActive();
    if (_reducedMotion == value) return;
    _reducedMotion = value;
    for (final entry in _entries.values) {
      if (value) {
        _halt(entry);
      } else {
        _run(entry);
      }
    }
  }

  /// Set whether the placement is currently trustworthy.
  set trackingStable(bool value) {
    _ensureActive();
    if (_trackingStable == value) return;
    _trackingStable = value;
    for (final entry in _entries.values) {
      if (!entry.running) continue;
      if (value) {
        _player.resume(entry.animationId);
      } else {
        _player.pause(entry.animationId);
      }
    }
  }

  /// Stop everything and put every node back at rest. Safe to call twice.
  void dispose() {
    if (_disposed) return;
    final entries = _entries.values.toList();
    _entries.clear();
    for (final entry in entries) {
      _halt(entry);
    }
    _disposed = true;
  }

  void _run(_Entry entry) {
    if (_player.isDisposed) return;
    final animation = entry.motion.build(entry.rest);
    entry.animationId = animation.id;
    _player.trackNode(entry.rest);
    _player.play(animation);
    entry.running = true;
    if (!_trackingStable) _player.pause(animation.id);
  }

  void _halt(_Entry entry, {bool restoreRest = true}) {
    if (!entry.running) return;
    entry.running = false;
    if (_player.isDisposed) return;
    _player.stop(entry.animationId);
    if (!restoreRest) return;
    final current = _player.getTracked(entry.rest.id) ?? entry.rest;
    final restored = entry.motion.restoreRest(current, entry.rest);
    _player.trackNode(restored);
    // Putting a node back is best effort: the scene may already be gone.
    unawaited(_applyNode(restored).catchError((Object _) {}));
  }

  void _ensureActive() {
    if (_disposed) {
      throw StateError('ARIdleMotionController has been disposed.');
    }
  }
}

class _Entry {
  _Entry(this.rest, this.motion);

  final ARNode rest;
  final ARIdleMotion motion;
  String animationId = '';
  bool running = false;
}
