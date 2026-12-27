import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final transform = ARSensorCoordinateTransform(
    sourceFrameId: 'android.sensor-event.device',
    targetFrameId: 'android.display.primary',
    rotationRowMajor: const <double>[0, -1, 0, 1, 0, 0, 0, 0, 1],
  );
  final profile = ARVerifiedSensorDisplayTransformProfile(
    platformId: 'android',
    deviceModelId: 'ExamplePhone-1',
    sensorFrameId: 'android.sensor-event.device',
    displayFrameId: 'android.display.primary',
    displayId: '0',
    orientationSource: 'android.resources.configuration+display.rotation',
    evidenceReference: 'fixture://device/example-phone-1/sen-66',
    verifiedAt: DateTime.utc(2026, 12, 27),
    mappings: <ARVerifiedDisplayOrientationMapping>[
      ARVerifiedDisplayOrientationMapping(
        orientation: ARDisplayOrientation.portrait,
        transform: transform,
      ),
    ],
  );

  ARSensorObservation sample({
    ARDisplayOrientation orientation = ARDisplayOrientation.portrait,
    String frame = 'android.sensor-event.device',
    String source = 'android.resources.configuration+display.rotation',
    String? displayId = '0',
    DateTime? orientationTime,
  }) => ARSensorObservation(
        kind: ARSensorObservationKind.accelerometer,
        observedAt: DateTime.utc(2026, 12, 27),
        x: 1,
        y: 0,
        z: 0,
        unit: ARSensorObservationUnit.metresPerSecondSquared,
        coordinateFrameId: frame,
        displayOrientation: ARDisplayOrientationObservation(
          orientation: orientation,
          observedAt: orientationTime ?? DateTime.utc(2026, 12, 27),
          source: source,
          displayId: displayId,
        ),
      );

  final now = DateTime.utc(2026, 12, 27, 0, 0, 1);

  test('resolves exact profile and maps a basis vector into display frame', () {
    final mapped = profile.transformObservation(
      platformId: 'android',
      deviceModelId: 'ExamplePhone-1',
      observation: sample(),
      now: now,
      maxOrientationAge: const Duration(seconds: 5),
    );
    expect(mapped, isNotNull);
    expect(ARVector3(mapped!.x, mapped.y, mapped.z), const ARVector3(0, 1, 0));
    expect(mapped.coordinateFrameId, 'android.display.primary');
    expect(mapped.unit, ARSensorObservationUnit.metresPerSecondSquared);
    expect(mapped.displayOrientation, isNotNull);
  });

  test('fails closed for mismatched platform, model, frame, source and display', () {
    final cases = <({String platform, String model, ARSensorObservation sample})>[
      (platform: 'ios', model: 'ExamplePhone-1', sample: sample()),
      (platform: 'android', model: 'OtherPhone', sample: sample()),
      (platform: 'android', model: 'ExamplePhone-1', sample: sample(frame: 'ios.core-motion.device')),
      (platform: 'android', model: 'ExamplePhone-1', sample: sample(source: 'unknown-adapter')),
      (platform: 'android', model: 'ExamplePhone-1', sample: sample(displayId: '1')),
    ];
    for (final item in cases) {
      expect(profile.resolve(
        platformId: item.platform,
        deviceModelId: item.model,
        observation: item.sample,
        now: now,
        maxOrientationAge: const Duration(seconds: 5),
      ), isNull);
    }
  });

  test('rejects unknown, unmapped, stale and future orientation evidence', () {
    for (final item in <ARSensorObservation>[
      sample(orientation: ARDisplayOrientation.unknown),
      sample(orientation: ARDisplayOrientation.landscape),
      sample(orientationTime: now.subtract(const Duration(seconds: 6))),
      sample(orientationTime: now.add(const Duration(seconds: 1))),
    ]) {
      expect(profile.resolve(
        platformId: 'android',
        deviceModelId: 'ExamplePhone-1',
        observation: item,
        now: now,
        maxOrientationAge: const Duration(seconds: 5),
      ), isNull);
    }
  });

  test('rejects duplicate orientations and frame-inconsistent mappings', () {
    expect(() => ARVerifiedSensorDisplayTransformProfile(
      platformId: 'android',
      deviceModelId: 'ExamplePhone-1',
      sensorFrameId: 'android.sensor-event.device',
      displayFrameId: 'android.display.primary',
      orientationSource: 'native',
      evidenceReference: 'fixture://test',
      verifiedAt: now,
      mappings: <ARVerifiedDisplayOrientationMapping>[
        ARVerifiedDisplayOrientationMapping(orientation: ARDisplayOrientation.portrait, transform: transform),
        ARVerifiedDisplayOrientationMapping(orientation: ARDisplayOrientation.portrait, transform: transform),
      ],
    ), throwsArgumentError);
    expect(() => ARVerifiedSensorDisplayTransformProfile(
      platformId: 'android',
      deviceModelId: 'ExamplePhone-1',
      sensorFrameId: 'wrong-frame',
      displayFrameId: 'android.display.primary',
      orientationSource: 'native',
      evidenceReference: 'fixture://test',
      verifiedAt: now,
      mappings: <ARVerifiedDisplayOrientationMapping>[
        ARVerifiedDisplayOrientationMapping(orientation: ARDisplayOrientation.portrait, transform: transform),
      ],
    ), throwsArgumentError);
  });
}
