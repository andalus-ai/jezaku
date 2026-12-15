import 'dart:math' as math;

import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/test_ar_engine_platform.dart';

/// Rotation angle in radians between two unit quaternions, in [0, pi].
double _angleBetween(ARQuaternion a, ARQuaternion b) {
  final d = (a.x * b.x + a.y * b.y + a.z * b.z + a.w * b.w).abs().clamp(0, 1);
  return 2 * math.acos(d.toDouble());
}

void main() {
  group('ARAnimation.spin', () {
    test('really turns: a quarter, a half and a full turn', () {
      final track = ARAnimation.spin(nodeId: 'n', period: 4).rotationTrack!;
      const start = ARQuaternion.identity();

      expect(_angleBetween(start, track.evaluate(0)), closeTo(0, 1e-6));
      expect(
        _angleBetween(start, track.evaluate(0.25)),
        closeTo(math.pi / 2, 1e-6),
      );
      expect(
        _angleBetween(start, track.evaluate(0.5)),
        closeTo(math.pi, 1e-6),
      );
      // Three quarters is the same orientation as a quarter turn backwards.
      expect(
        _angleBetween(start, track.evaluate(0.75)),
        closeTo(math.pi / 2, 1e-6),
      );
      // A whole turn is back where it started, so the loop has no jump.
      expect(_angleBetween(start, track.evaluate(1)), closeTo(0, 1e-6));
    });
  });

  group('ARIdleMotion', () {
    const rest = ARNode(
      id: 'mascot',
      position: ARVector3(1, 0, -2),
      scale: ARVector3(2, 2, 2),
    );

    test('values are clamped to a calm range', () {
      expect(ARIdleMotion.spin(periodSeconds: 0).periodSeconds, 0.5);
      expect(ARIdleMotion.spin(periodSeconds: 9999).periodSeconds, 60);
      expect(ARIdleMotion.spin(periodSeconds: double.nan).periodSeconds, 0.5);
      expect(ARIdleMotion.bob(heightMeters: 5).amount, 0.25);
      expect(ARIdleMotion.bob(heightMeters: -1).amount, 0);
      expect(ARIdleMotion.breathe(fraction: 3).amount, 0.2);
    });

    test('equal presets compare equal', () {
      expect(ARIdleMotion.bob(), ARIdleMotion.bob());
      expect(ARIdleMotion.bob().hashCode, ARIdleMotion.bob().hashCode);
      expect(ARIdleMotion.bob(), isNot(ARIdleMotion.bob(heightMeters: 0.1)));
      expect(ARIdleMotion.spin(), isNot(ARIdleMotion.breathe()));
    });

    test('a zero spin axis falls back to up', () {
      final motion = ARIdleMotion.spin(axis: const ARVector3.zero());
      expect(motion.axis.y, 1);
    });

    test('spin keeps the rest rotation as its starting point', () {
      final tilted = rest.copyWith(
        rotation: ARQuaternion.axisAngle(ARVector3.right, 0.4),
      );
      final animation = ARIdleMotion.spin().build(tilted);

      expect(animation.wrapMode, ARAnimationWrapMode.loop);
      final first = animation.rotationTrack!.evaluate(0);
      expect(_angleBetween(first, tilted.rotation), closeTo(0, 1e-6));
      expect(animation.positionTrack, isNull);
      expect(animation.scaleTrack, isNull);
    });

    test('bob rises from the rest position and never goes below it', () {
      final animation = ARIdleMotion.bob(heightMeters: 0.1).build(rest);
      final track = animation.positionTrack!;

      expect(animation.wrapMode, ARAnimationWrapMode.pingPong);
      for (final t in [0.0, 0.25, 0.5, 0.75, 1.0]) {
        final p = track.evaluate(t);
        expect(p.y, greaterThanOrEqualTo(rest.position.y - 1e-9));
        expect(p.x, rest.position.x);
        expect(p.z, rest.position.z);
      }
      expect(track.evaluate(0).y, closeTo(0, 1e-9));
      expect(track.evaluate(1).y, closeTo(0.1, 1e-9));
    });

    test('breathe scales relative to the rest scale', () {
      final animation = ARIdleMotion.breathe(fraction: 0.1).build(rest);
      final track = animation.scaleTrack!;

      expect(track.evaluate(0).x, closeTo(2, 1e-9));
      expect(track.evaluate(1).x, closeTo(2.2, 1e-9));
    });

    test('ids are stable per node and kind', () {
      expect(ARIdleMotion.spin().build(rest).id, 'mascot_idle_spin');
      expect(ARIdleMotion.bob().build(rest).id, 'mascot_idle_bob');
      expect(ARIdleMotion.breathe().build(rest).id, 'mascot_idle_breathe');
      expect(
        ARIdleMotion.spin(periodSeconds: 3).build(rest).id,
        ARIdleMotion.spin(periodSeconds: 9).build(rest).id,
      );
    });

    test('restoreRest resets only the channel the motion drives', () {
      final moved = rest.copyWith(
        position: const ARVector3(5, 5, 5),
        scale: const ARVector3(3, 3, 3),
        rotation: ARQuaternion.axisAngle(ARVector3.up, 1),
      );

      final afterSpin = ARIdleMotion.spin().restoreRest(moved, rest);
      expect(afterSpin.rotation, rest.rotation);
      expect(afterSpin.position, moved.position);
      expect(afterSpin.scale, moved.scale);

      final afterBob = ARIdleMotion.bob().restoreRest(moved, rest);
      expect(afterBob.position, rest.position);
      expect(afterBob.scale, moved.scale);

      final afterBreathe = ARIdleMotion.breathe().restoreRest(moved, rest);
      expect(afterBreathe.scale, rest.scale);
      expect(afterBreathe.position, moved.position);
    });
  });

  group('ARIdleMotionController', () {
    late ArEngineTestHarness harness;
    late ARController arController;
    late ARAnimationPlayer player;
    late ARIdleMotionController idle;
    late List<ARNode> applied;

    const rest = ARNode(id: 'mascot', position: ARVector3(0, 1, -3));
    const other = ARNode(id: 'arrow');

    setUp(() async {
      harness = ArEngineTestHarness.install();
      arController = await harness.createController();
      player = ARAnimationPlayer(arController);
      applied = <ARNode>[];
      idle = ARIdleMotionController(
        player: player,
        applyNode: (node) async => applied.add(node),
      );
    });

    tearDown(() async {
      idle.dispose();
      player.dispose();
      await arController.dispose();
      harness.restore();
    });

    test('start runs the motion and stop restores the rest pose', () {
      idle.start(rest, ARIdleMotion.bob());

      expect(idle.isMoving('mascot'), isTrue);
      expect(player.isPlaying('mascot_idle_bob'), isTrue);
      expect(idle.requestedCount, 1);

      idle.stop('mascot');

      expect(idle.isMoving('mascot'), isFalse);
      expect(player.isPlaying('mascot_idle_bob'), isFalse);
      expect(idle.requestedCount, 0);
      expect(applied.single.position, rest.position);
    });

    test('starting again replaces the motion instead of stacking', () {
      idle.start(rest, ARIdleMotion.bob());
      idle.start(rest, ARIdleMotion.spin());

      expect(player.isPlaying('mascot_idle_bob'), isFalse);
      expect(player.isPlaying('mascot_idle_spin'), isTrue);
      expect(idle.requestedCount, 1);
    });

    test('several nodes move independently', () {
      idle.start(rest, ARIdleMotion.bob());
      idle.start(other, ARIdleMotion.spin());
      idle.stop('mascot');

      expect(idle.isMoving('mascot'), isFalse);
      expect(idle.isMoving('arrow'), isTrue);
    });

    test('stop without restoring leaves the scene alone', () {
      idle.start(rest, ARIdleMotion.bob());
      idle.stop('mascot', restoreRest: false);

      expect(player.isPlaying('mascot_idle_bob'), isFalse);
      expect(idle.requestedCount, 0);
      expect(applied, isEmpty);
    });

    test('stopping a node with no motion does nothing', () {
      idle.stop('unknown');
      expect(applied, isEmpty);
    });

    test('reduced motion stops everything and remembers the request', () {
      idle.start(rest, ARIdleMotion.bob());
      idle.reducedMotion = true;

      expect(idle.isMoving('mascot'), isFalse);
      expect(player.isPlaying('mascot_idle_bob'), isFalse);
      expect(idle.requestedCount, 1);
      expect(applied.single.position, rest.position);
    });

    test('starting under reduced motion keeps the object still', () {
      idle.reducedMotion = true;
      idle.start(rest, ARIdleMotion.spin());

      expect(idle.isMoving('mascot'), isFalse);
      expect(player.isPlaying('mascot_idle_spin'), isFalse);
      expect(applied, isEmpty);
      expect(idle.requestedCount, 1);
    });

    test('turning reduced motion off restarts the requested motion', () {
      idle.reducedMotion = true;
      idle.start(rest, ARIdleMotion.spin());
      idle.reducedMotion = false;

      expect(idle.isMoving('mascot'), isTrue);
    });

    test('tracking loss pauses and recovery resumes', () {
      idle.start(rest, ARIdleMotion.bob());

      idle.trackingStable = false;
      expect(player.isPlaying('mascot_idle_bob'), isTrue);
      expect(player.isPaused('mascot_idle_bob'), isTrue);
      expect(idle.isMoving('mascot'), isFalse);

      idle.trackingStable = true;
      expect(player.isPaused('mascot_idle_bob'), isFalse);
      expect(idle.isMoving('mascot'), isTrue);
    });

    test('a motion started while tracking is lost starts paused', () {
      idle.trackingStable = false;
      idle.start(rest, ARIdleMotion.bob());

      expect(player.isPlaying('mascot_idle_bob'), isTrue);
      expect(idle.isMoving('mascot'), isFalse);

      idle.trackingStable = true;
      expect(idle.isMoving('mascot'), isTrue);
    });

    test('recovering tracking does not restart a motion reduced motion '
        'stopped', () {
      idle.start(rest, ARIdleMotion.bob());
      idle.reducedMotion = true;
      idle.trackingStable = false;
      idle.trackingStable = true;

      expect(idle.isMoving('mascot'), isFalse);
      expect(player.isPlaying('mascot_idle_bob'), isFalse);
    });

    test('dispose stops everything, restores nodes and is idempotent', () {
      idle.start(rest, ARIdleMotion.bob());
      idle.start(other, ARIdleMotion.spin());

      idle.dispose();
      idle.dispose();

      expect(player.isPlaying('mascot_idle_bob'), isFalse);
      expect(player.isPlaying('arrow_idle_spin'), isFalse);
      expect(applied, hasLength(2));
      expect(() => idle.start(rest, ARIdleMotion.bob()), throwsStateError);
      expect(() => idle.reducedMotion = true, throwsStateError);
    });

    test('a player disposed first does not make the controller throw', () {
      idle.start(rest, ARIdleMotion.bob());
      player.dispose();

      expect(() => idle.stop('mascot'), returnsNormally);
      expect(() => idle.dispose(), returnsNormally);
      expect(idle.isMoving('mascot'), isFalse);
    });

    test('a failing scene update while restoring is swallowed', () async {
      final failing = ARIdleMotionController(
        player: player,
        applyNode: (node) async => throw StateError('scene gone'),
      );
      failing.start(other, ARIdleMotion.spin());

      expect(() => failing.stop('arrow'), returnsNormally);
      await pumpEventQueue();
      failing.dispose();
    });
  });
}
