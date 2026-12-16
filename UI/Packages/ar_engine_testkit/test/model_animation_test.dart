import 'package:ar_engine/ar_engine.dart';
import 'package:ar_engine_testkit/ar_engine_testkit.dart';
import 'package:flutter_test/flutter_test.dart';

const _clips = <ARModelAnimationClip>[
  ARModelAnimationClip(
    index: 0,
    name: 'walk',
    durationSeconds: 2,
    channelCount: 4,
  ),
];

ARModelAsset _assetWithClips() {
  return ARModelAsset.fromPath('models/mascot.glb').withAnimationInfo(
    const ARModelAnimationInfo(clips: _clips, jointCount: 12),
  );
}

void main() {
  group('FakeARModelAnimationController', () {
    test('conforms to the controller contract', () async {
      final violations = await verifyModelAnimationControllerContract(
        create: FakeARModelAnimationController.new,
        elapse: (controller, elapsed) async {
          (controller as FakeARModelAnimationController).advance(elapsed);
        },
        positionToleranceSeconds: 1e-6,
      );

      expect(violations, isEmpty, reason: violations.join('\n'));
    });

    test('the contract check catches a controller that breaks the rules',
        () async {
      final violations = await verifyModelAnimationControllerContract(
        create: _NeverCompletes.new,
        elapse: (controller, elapsed) async {
          (controller as _NeverCompletes).advance(elapsed);
        },
        positionToleranceSeconds: 1e-6,
      );

      expect(violations, isNotEmpty);
      expect(
        violations.any((v) => v.contains('completion')),
        isTrue,
        reason: violations.join('\n'),
      );
    });

    test('records its calls for assertions', () async {
      final controller = FakeARModelAnimationController(_clips);
      await controller.play(_clips.first);
      await controller.pause();

      expect(controller.calls, ['play(0)', 'pause']);
    });

    test('time only moves when the test advances it', () async {
      final controller = FakeARModelAnimationController(_clips);
      await controller.play(_clips.first);
      expect(controller.state.positionSeconds, 0);

      controller.advance(const Duration(milliseconds: 250));
      expect(controller.state.positionSeconds, closeTo(0.25, 1e-9));
    });

    test('advancing a disposed controller throws', () async {
      final controller = FakeARModelAnimationController(_clips);
      await controller.dispose();

      expect(
        () => controller.advance(const Duration(seconds: 1)),
        throwsStateError,
      );
    });
  });

  group('ARModelAnimationState', () {
    test('progress is clamped and safe for a clip with no length', () {
      expect(const ARModelAnimationState().progress, 0);
      expect(
        const ARModelAnimationState(
          phase: ARModelAnimationPhase.playing,
          clipIndex: 0,
          positionSeconds: 1,
          durationSeconds: 4,
        ).progress,
        0.25,
      );
      expect(
        const ARModelAnimationState(
          positionSeconds: 9,
          durationSeconds: 4,
        ).progress,
        1,
      );
      expect(
        const ARModelAnimationState(
          positionSeconds: -1,
          durationSeconds: 4,
        ).progress,
        0,
      );
    });

    test('equal states compare equal', () {
      expect(
        const ARModelAnimationState(phase: ARModelAnimationPhase.paused),
        const ARModelAnimationState(phase: ARModelAnimationPhase.paused),
      );
      expect(
        const ARModelAnimationState(phase: ARModelAnimationPhase.paused),
        isNot(const ARModelAnimationState()),
      );
    });

    test('speed clamping', () {
      expect(clampModelAnimationSpeed(1), 1);
      expect(clampModelAnimationSpeed(0.01), minModelAnimationSpeed);
      expect(clampModelAnimationSpeed(50), maxModelAnimationSpeed);
      expect(clampModelAnimationSpeed(double.nan), 1);
      expect(clampModelAnimationSpeed(double.infinity), 1);
    });
  });

  group('ARCapabilities.supportsModelAnimation', () {
    test('is off by default and survives a map round trip', () {
      expect(const ARCapabilities(isARSupported: true).supportsModelAnimation,
          isFalse);
      expect(const ARCapabilities.unsupported().supportsModelAnimation, isFalse);
      expect(
        ARCapabilities.fromMap(const <String, Object?>{'isARSupported': true})
            .supportsModelAnimation,
        isFalse,
      );

      const on = ARCapabilities(isARSupported: true, supportsModelAnimation: true);
      expect(ARCapabilities.fromMap(on.toMap()), on);
      expect(on.copyWith(supportsModelAnimation: false), isNot(on));
    });
  });

  group('ARController.openModelAnimation', () {
    late ArEngineTestHarness harness;
    late TestArEnginePlatform platform;

    Future<ARController> controllerWith({required bool supported}) async {
      platform = TestArEnginePlatform(
        capabilities: ARCapabilities(
          isARSupported: true,
          supportsWorldTracking: true,
          supportsHitTesting: true,
          supportsModelAnimation: supported,
        ),
      );
      harness = ArEngineTestHarness.install(platform: platform);
      return harness.createController();
    }

    tearDown(() => harness.restore());

    test('hands out the platform controller with the model clips', () async {
      final ar = await controllerWith(supported: true);
      final animation = await ar.openModelAnimation(
        nodeId: 'mascot',
        asset: _assetWithClips(),
      );

      expect(platform.modelAnimationControllers, hasLength(1));
      expect(animation.clips.single.name, 'walk');
      await animation.play(animation.clips.single, loop: true);
      expect(animation.state.phase, ARModelAnimationPhase.playing);

      await animation.dispose();
      await ar.dispose();
    });

    test('a backend without model animation throws ARNotSupportedException',
        () async {
      final ar = await controllerWith(supported: false);

      await expectLater(
        ar.openModelAnimation(nodeId: 'mascot', asset: _assetWithClips()),
        throwsA(isA<ARNotSupportedException>()),
      );
      expect(platform.modelAnimationControllers, isEmpty);
      await ar.dispose();
    });

    test('a model with no clips is an argument error, not "unsupported"',
        () async {
      final ar = await controllerWith(supported: true);

      await expectLater(
        ar.openModelAnimation(
          nodeId: 'rock',
          asset: ARModelAsset.fromPath('models/rock.glb'),
        ),
        throwsArgumentError,
      );
      expect(platform.modelAnimationControllers, isEmpty);
      await ar.dispose();
    });

    test('a session closed while opening disposes the new controller',
        () async {
      final ar = await controllerWith(supported: true);
      final pending = ar.openModelAnimation(
        nodeId: 'mascot',
        asset: _assetWithClips(),
      );
      // Listen before disposing: the call fails while dispose() is running.
      final outcome = expectLater(pending, throwsStateError);
      await ar.dispose();
      await outcome;
      for (final created in platform.modelAnimationControllers) {
        expect(created.isDisposed, isTrue);
      }
    });
  });
}

/// A deliberately wrong controller: its clips never reach the end.
class _NeverCompletes extends FakeARModelAnimationController {
  _NeverCompletes(super.clips);

  @override
  void advance(Duration elapsed) {
    // Looping forever on a clip that was asked to play once.
    if (state.isPlaying && !state.loop) {
      return;
    }
    super.advance(elapsed);
  }
}
