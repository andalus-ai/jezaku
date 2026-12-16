import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/test_ar_engine_platform.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const clips = ARModelAnimationInfo(
    clips: <ARModelAnimationClip>[
      ARModelAnimationClip(
        index: 0,
        name: 'Walk',
        durationSeconds: 1.5,
        channelCount: 3,
      ),
    ],
  );

  test('capabilities never claim model animation unless a backend opts in',
      () {
    expect(const ARCapabilities.unsupported().supportsModelAnimation, isFalse);
    expect(
      const ARCapabilities(isARSupported: true, supportsWorldTracking: true)
          .supportsModelAnimation,
      isFalse,
    );
    expect(
      ARCapabilities.fromMap(const <String, Object?>{'isARSupported': true})
          .supportsModelAnimation,
      isFalse,
    );
  });

  test('a backend without clip playback reports it as unsupported', () async {
    final original = ArEnginePlatform.instance;
    final harness = ArEngineTestHarness.install();
    addTearDown(() {
      harness.restore();
      ArEnginePlatform.instance = original;
    });
    final ar = await harness.createController(const ARSessionConfig());
    addTearDown(ar.dispose);

    final asset = ARModelAsset.fromPath('assets/models/fox.glb')
        .withAnimationInfo(clips);

    await expectLater(
      ar.openModelAnimation(nodeId: 'fox', asset: asset),
      throwsA(isA<ARNotSupportedException>()),
    );
  });
}
