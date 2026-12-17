import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_objects/services/idle_motion_metadata.dart';
import 'package:jejaku/features/ar_objects/services/scene_idle_motion_coordinator.dart';
import 'package:jezaku_ar/jezaku_ar.dart';

class _Call {
  const _Call(this.name, this.nodeId, [this.detail]);

  final String name;
  final String nodeId;
  final Object? detail;

  @override
  String toString() => '$name($nodeId${detail == null ? '' : ', $detail'})';
}

class _FakePort implements IdleMotionPort {
  final List<_Call> calls = <_Call>[];
  final List<ARNode> started = <ARNode>[];
  bool? reduced;
  bool? stable;
  bool disposed = false;

  List<String> get names => [for (final c in calls) c.toString()];

  @override
  void start(ARNode rest, ARIdleMotion motion) {
    started.add(rest);
    calls.add(_Call('start', rest.id, motion.kind.name));
  }

  @override
  void stop(String nodeId, {bool restoreRest = true}) =>
      calls.add(_Call('stop', nodeId, restoreRest ? 'restore' : 'keep'));

  @override
  set reducedMotion(bool value) => reduced = value;

  @override
  set trackingStable(bool value) => stable = value;

  @override
  void dispose() => disposed = true;
}

JejakuPlacedMemory _placed(
  String nodeId, {
  Map<String, Object?> metadata = const <String, Object?>{},
  bool model = true,
}) {
  return JejakuPlacedMemory(
    memory: JejakuGeoAnchor(
      id: 'memory_$nodeId',
      latitude: -6.2,
      longitude: 106.8,
      metadata: <String, Object?>{
        if (model) 'modelPath': 'models/mascot.glb',
        ...metadata,
      },
    ),
    anchorId: 'anchor_$nodeId',
    nodeId: nodeId,
  );
}

void main() {
  group('idleMotionFromMetadata', () {
    test('no key means no motion', () {
      expect(idleMotionFromMetadata(const <String, Object?>{}), isNull);
    });

    test('a bare kind uses the defaults', () {
      expect(
        idleMotionFromMetadata(const {'idleMotion': 'bob'}),
        ARIdleMotion.bob(),
      );
      expect(
        idleMotionFromMetadata(const {'idleMotion': ' Spin '}),
        ARIdleMotion.spin(),
      );
      expect(
        idleMotionFromMetadata(const {'idleMotion': 'breathe'}),
        ARIdleMotion.breathe(),
      );
    });

    test('an object can set the numbers', () {
      expect(
        idleMotionFromMetadata(const {
          'idleMotion': {
            'kind': 'bob',
            'periodSeconds': 2,
            'heightMeters': 0.05,
          },
        }),
        ARIdleMotion.bob(periodSeconds: 2, heightMeters: 0.05),
      );
      expect(
        idleMotionFromMetadata(const {
          'idleMotion': {'kind': 'breathe', 'fraction': 0.1},
        }),
        ARIdleMotion.breathe(fraction: 0.1),
      );
    });

    test('out-of-range numbers are clamped, not rejected', () {
      final motion = idleMotionFromMetadata(const {
        'idleMotion': {'kind': 'spin', 'periodSeconds': 100000},
      });
      expect(motion?.periodSeconds, 60);
    });

    test('anything not understood means no motion', () {
      expect(idleMotionFromMetadata(const {'idleMotion': 'dance'}), isNull);
      expect(idleMotionFromMetadata(const {'idleMotion': 3}), isNull);
      expect(idleMotionFromMetadata(const {'idleMotion': true}), isNull);
      expect(idleMotionFromMetadata(const {'idleMotion': <Object?>[]}), isNull);
      expect(
        idleMotionFromMetadata(const {
          'idleMotion': {'kind': 7},
        }),
        isNull,
      );
      expect(
        idleMotionFromMetadata(const {
          'idleMotion': {'periodSeconds': 3},
        }),
        isNull,
      );
    });

    test('non-numeric or non-finite numbers fall back to the defaults', () {
      expect(
        idleMotionFromMetadata(const {
          'idleMotion': {
            'kind': 'bob',
            'periodSeconds': 'fast',
            'heightMeters': double.nan,
          },
        }),
        ARIdleMotion.bob(),
      );
    });
  });

  group('SceneIdleMotionCoordinator', () {
    late _FakePort port;
    late Map<String, ARNode> scene;
    late SceneIdleMotionCoordinator coordinator;

    setUp(() {
      port = _FakePort();
      scene = <String, ARNode>{
        'n1': const ARNode(id: 'n1', position: ARVector3(0, 1, -2)),
        'n2': const ARNode(id: 'n2'),
      };
      coordinator = SceneIdleMotionCoordinator(
        port: port,
        restNodeFor: (placed) => scene[placed.nodeId],
      );
    });

    test('a model that asks for idle motion starts', () {
      coordinator.onSceneSynced(
        JejakuMemorySceneSyncResult(
          added: [
            _placed('n1', metadata: {'idleMotion': 'bob'}),
          ],
        ),
      );

      expect(port.names, ['start(n1, bob)']);
      expect(coordinator.isActive('n1'), isTrue);
      expect(coordinator.activeCount, 1);
    });

    test('a model that says nothing stays still', () {
      coordinator.onSceneSynced(
        JejakuMemorySceneSyncResult(added: [_placed('n1')]),
      );

      expect(port.calls, isEmpty);
      expect(coordinator.activeCount, 0);
    });

    test('a photo frame never moves, even if its metadata asks', () {
      coordinator.onSceneSynced(
        JejakuMemorySceneSyncResult(
          added: [
            _placed('n1', metadata: {'idleMotion': 'spin'}, model: false),
          ],
        ),
      );

      expect(port.calls, isEmpty);
    });

    test('a node the scene does not know is skipped', () {
      coordinator.onSceneSynced(
        JejakuMemorySceneSyncResult(
          added: [
            _placed('ghost', metadata: {'idleMotion': 'bob'}),
          ],
        ),
      );

      expect(port.calls, isEmpty);
      expect(coordinator.activeCount, 0);
    });

    test('removed nodes stop without pushing a pose into the scene', () {
      final placed = _placed('n1', metadata: {'idleMotion': 'bob'});
      coordinator.onSceneSynced(JejakuMemorySceneSyncResult(added: [placed]));
      port.calls.clear();

      coordinator.onSceneSynced(JejakuMemorySceneSyncResult(removed: [placed]));

      expect(port.names, ['stop(n1, keep)']);
      expect(coordinator.activeCount, 0);
    });

    test('an update restarts from the node the scene just rebuilt, without '
        'restoring the stale one', () {
      final placed = _placed('n1', metadata: {'idleMotion': 'bob'});
      coordinator.onSceneSynced(JejakuMemorySceneSyncResult(added: [placed]));
      port.calls.clear();
      // The scene rewrote the node (new anchor, caption or metadata).
      scene['n1'] = const ARNode(id: 'n1', position: ARVector3(0, 1.5, -3));

      coordinator.onSceneSynced(JejakuMemorySceneSyncResult(updated: [placed]));

      expect(port.names, ['stop(n1, keep)', 'start(n1, bob)']);
      expect(port.started.last.position, const ARVector3(0, 1.5, -3));
      expect(coordinator.isActive('n1'), isTrue);
    });

    test('an update that changes the motion switches without restoring', () {
      coordinator.onSceneSynced(
        JejakuMemorySceneSyncResult(
          added: [
            _placed('n1', metadata: {'idleMotion': 'bob'}),
          ],
        ),
      );
      port.calls.clear();

      coordinator.onSceneSynced(
        JejakuMemorySceneSyncResult(
          updated: [
            _placed('n1', metadata: {'idleMotion': 'spin'}),
          ],
        ),
      );

      expect(port.names, ['stop(n1, keep)', 'start(n1, spin)']);
      expect(coordinator.activeCount, 1);
    });

    test('an update whose node cannot be rebuilt stops and does not restart',
        () {
      final placed = _placed('n1', metadata: {'idleMotion': 'bob'});
      coordinator.onSceneSynced(JejakuMemorySceneSyncResult(added: [placed]));
      port.calls.clear();
      scene.remove('n1');

      coordinator.onSceneSynced(JejakuMemorySceneSyncResult(updated: [placed]));

      expect(port.names, ['stop(n1, keep)']);
      expect(coordinator.activeCount, 0);
    });

    test('an update that drops the request stops without restoring', () {
      coordinator.onSceneSynced(
        JejakuMemorySceneSyncResult(
          added: [
            _placed('n1', metadata: {'idleMotion': 'bob'}),
          ],
        ),
      );
      port.calls.clear();

      coordinator.onSceneSynced(
        JejakuMemorySceneSyncResult(updated: [_placed('n1')]),
      );

      expect(port.names, ['stop(n1, keep)']);
      expect(coordinator.activeCount, 0);
    });

    test('an update can start motion on a node that had none', () {
      coordinator.onSceneSynced(
        JejakuMemorySceneSyncResult(updated: [_placed('n2')]),
      );
      expect(port.calls, isEmpty);

      coordinator.onSceneSynced(
        JejakuMemorySceneSyncResult(
          updated: [
            _placed('n2', metadata: {'idleMotion': 'breathe'}),
          ],
        ),
      );
      expect(port.names, ['start(n2, breathe)']);
    });

    test('a node re-added under a moving id is treated as new', () {
      final placed = _placed('n1', metadata: {'idleMotion': 'bob'});
      coordinator.onSceneSynced(JejakuMemorySceneSyncResult(added: [placed]));
      port.calls.clear();

      coordinator.onSceneSynced(JejakuMemorySceneSyncResult(added: [placed]));

      expect(port.names, ['stop(n1, keep)', 'start(n1, bob)']);
      expect(coordinator.activeCount, 1);
    });

    test('several nodes are handled independently in one sync', () {
      coordinator.onSceneSynced(
        JejakuMemorySceneSyncResult(
          added: [
            _placed('n1', metadata: {'idleMotion': 'bob'}),
            _placed('n2', metadata: {'idleMotion': 'spin'}),
          ],
        ),
      );

      expect(port.names, ['start(n1, bob)', 'start(n2, spin)']);
      expect(coordinator.activeCount, 2);
    });

    test('reduced motion and tracking flags are passed through', () {
      coordinator.reducedMotion = true;
      coordinator.trackingStable = false;

      expect(port.reduced, isTrue);
      expect(port.stable, isFalse);
    });

    test('after dispose nothing reaches the port and dispose is repeatable',
        () {
      coordinator.onSceneSynced(
        JejakuMemorySceneSyncResult(
          added: [
            _placed('n1', metadata: {'idleMotion': 'bob'}),
          ],
        ),
      );
      coordinator.dispose();
      coordinator.dispose();
      port.calls.clear();
      port.reduced = null;

      coordinator.onSceneSynced(
        JejakuMemorySceneSyncResult(
          added: [
            _placed('n2', metadata: {'idleMotion': 'bob'}),
          ],
        ),
      );
      coordinator.reducedMotion = true;

      expect(port.disposed, isTrue);
      expect(port.calls, isEmpty);
      expect(port.reduced, isNull);
      expect(coordinator.activeCount, 0);
    });
  });
}
