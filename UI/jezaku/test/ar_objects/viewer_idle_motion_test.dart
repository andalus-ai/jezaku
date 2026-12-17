import 'package:ar_engine/ar_engine.dart';
import 'package:ar_engine_testkit/ar_engine_testkit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_objects/services/scene_idle_motion_coordinator.dart';
import 'package:jejaku/features/ar_objects/services/viewer_idle_motion.dart';
import 'package:jezaku_ar/jezaku_ar.dart';

class _Port implements IdleMotionPort {
  final List<String> calls = <String>[];
  bool? reduced;
  bool? stable;
  bool disposed = false;

  @override
  void start(ARNode rest, ARIdleMotion motion) =>
      calls.add('start(${rest.id}, ${motion.kind.name})');

  @override
  void stop(String nodeId, {bool restoreRest = true}) =>
      calls.add('stop($nodeId)');

  @override
  set reducedMotion(bool value) => reduced = value;

  @override
  set trackingStable(bool value) => stable = value;

  @override
  void dispose() => disposed = true;
}

JejakuPlacedMemory _placed(String nodeId, {String? idleMotion}) {
  return JejakuPlacedMemory(
    memory: JejakuGeoAnchor(
      id: 'memory_$nodeId',
      latitude: -6.2,
      longitude: 106.8,
      metadata: <String, Object?>{
        'modelPath': 'models/mascot.glb',
        if (idleMotion != null) 'idleMotion': idleMotion,
      },
    ),
    anchorId: 'anchor_$nodeId',
    nodeId: nodeId,
  );
}

void main() {
  late ArEngineTestHarness arHarness;

  setUp(() {
    arHarness = ArEngineTestHarness.install();
  });

  tearDown(() {
    arHarness.restore();
  });

  group('with a fake port', () {
    late List<_Port> ports;
    late ViewerIdleMotion idle;
    late ARController controller;
    late JejakuMemoryARScene scene;

    setUp(() async {
      ports = <_Port>[];
      controller = await arHarness.createController();
      scene = JejakuMemoryARScene(controller: controller);
      idle = ViewerIdleMotion(
        coordinatorFactory: (controller, scene) {
          final port = _Port();
          ports.add(port);
          return SceneIdleMotionCoordinator(
            port: port,
            restNodeFor: (placed) => ARNode(id: placed.nodeId),
          );
        },
      );
    });

    tearDown(() async {
      idle.detach();
      await controller.dispose();
    });

    test('without a session a scene sync does nothing', () {
      idle.onSceneSynced(
        JejakuMemorySceneSyncResult(added: [_placed('n1', idleMotion: 'bob')]),
      );

      expect(idle.isAttached, isFalse);
      expect(idle.activeCount, 0);
      expect(ports, isEmpty);
    });

    test('an attached session moves the models that ask to', () {
      idle.attach(controller, scene);

      idle.onSceneSynced(
        JejakuMemorySceneSyncResult(
          added: [
            _placed('n1', idleMotion: 'bob'),
            _placed('n2'),
          ],
        ),
      );

      expect(idle.isAttached, isTrue);
      expect(idle.activeCount, 1);
      expect(ports.single.calls, ['start(n1, bob)']);
    });

    test('flags set before a session are applied to it', () {
      idle
        ..reducedMotion = true
        ..trackingStable = false;

      idle.attach(controller, scene);

      expect(ports.single.reduced, isTrue);
      expect(ports.single.stable, isFalse);
    });

    test('flags set during a session reach it', () {
      idle.attach(controller, scene);

      idle
        ..reducedMotion = true
        ..trackingStable = false;

      expect(ports.single.reduced, isTrue);
      expect(ports.single.stable, isFalse);
    });

    test('detaching stops the session, is repeatable, and ignores later syncs',
        () {
      idle.attach(controller, scene);
      idle.onSceneSynced(
        JejakuMemorySceneSyncResult(added: [_placed('n1', idleMotion: 'bob')]),
      );

      idle.detach();
      idle.detach();
      idle.onSceneSynced(
        JejakuMemorySceneSyncResult(added: [_placed('n2', idleMotion: 'bob')]),
      );

      expect(ports.single.disposed, isTrue);
      expect(ports.single.calls, ['start(n1, bob)']);
      expect(idle.isAttached, isFalse);
      expect(idle.activeCount, 0);
    });

    test('attaching again replaces the earlier session', () {
      idle.attach(controller, scene);
      idle.attach(controller, scene);

      expect(ports, hasLength(2));
      expect(ports.first.disposed, isTrue);
      expect(ports.last.disposed, isFalse);
      expect(idle.isAttached, isTrue);
    });
  });

  test('the real session animates the rest node of a placed model and lets '
      'go on detach', () async {
    final controller = await arHarness.createController();
    final scene = JejakuMemoryARScene(controller: controller);
    final placed = await scene.placeMemory(
      origin: const JejakuGeoOrigin(latitude: -6.2, longitude: 106.8),
      memory: const JejakuGeoAnchor(
        id: 'mascot',
        latitude: -6.2,
        longitude: 106.8,
        metadata: <String, Object?>{
          'modelPath': 'models/mascot.glb',
          'idleMotion': 'bob',
        },
      ),
    );
    final idle = ViewerIdleMotion()..attach(controller, scene);

    idle.onSceneSynced(JejakuMemorySceneSyncResult(added: [placed]));

    expect(idle.activeCount, 1);

    idle.detach();

    expect(idle.activeCount, 0);
    expect(idle.isAttached, isFalse);
    await controller.dispose();
  });
}
