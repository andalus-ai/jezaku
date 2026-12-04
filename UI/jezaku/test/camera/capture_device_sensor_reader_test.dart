import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/camera/models/capture_sensor_snapshot.dart';
import 'package:jejaku/features/camera/services/capture_device_sensor_reader.dart';

const _fallback = CaptureSensorSnapshot(
  latitude: -6.9175,
  longitude: 107.6191,
  altitudeMeters: 714.2,
  headingDegrees: 90,
  pitchDegrees: -2,
  rollDegrees: 0.4,
  gpsAccuracyMeters: 3.2,
  anchorType: 'Hybrid geo/orientation',
  captureSource: 'GPS + compass + gyro',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('normalizeCompassHeading', () {
    test('keeps a heading within a turn', () {
      expect(normalizeCompassHeading(0), 0);
      expect(normalizeCompassHeading(359.5), 359.5);
    });

    test('wraps headings over a full turn and below zero', () {
      expect(normalizeCompassHeading(360), 0);
      expect(normalizeCompassHeading(450), 90);
      expect(normalizeCompassHeading(-90), 270);
    });
  });

  group('attitudeFromAccelerometer', () {
    test('lying flat face up is level', () {
      final attitude = attitudeFromAccelerometer(x: 0, y: 0, z: 9.81);

      expect(attitude.pitchDegrees, closeTo(0, 1e-9));
      expect(attitude.rollDegrees, closeTo(0, 1e-9));
    });

    test('standing upright rolls 90 degrees', () {
      final attitude = attitudeFromAccelerometer(x: 0, y: 9.81, z: 0);

      expect(attitude.pitchDegrees, closeTo(0, 1e-9));
      expect(attitude.rollDegrees, closeTo(90, 1e-9));
    });

    test('tilting along x pitches the other way', () {
      final attitude = attitudeFromAccelerometer(x: 9.81, y: 0, z: 0);

      expect(attitude.pitchDegrees, closeTo(-90, 1e-9));
    });
  });

  group('captureSourceFor', () {
    String source({required bool location, required bool orientation}) {
      return captureSourceFor(
        hasDeviceLocation: location,
        hasDeviceOrientation: orientation,
        fallbackSource: 'Demo',
      );
    }

    test('names the sensors that answered', () {
      expect(
        source(location: true, orientation: true),
        'Device GPS + compass + accelerometer',
      );
      expect(
        source(location: true, orientation: false),
        'Device GPS + orientation fallback',
      );
      expect(
        source(location: false, orientation: true),
        'Demo location + device compass/accelerometer',
      );
    });

    test('keeps the fallback when no sensor answered', () {
      expect(source(location: false, orientation: false), 'Demo');
    });
  });

  group('CaptureDeviceSensorReader', () {
    test('answers null instead of throwing without a location plugin',
        () async {
      final reader = CaptureDeviceSensorReader();
      addTearDown(reader.dispose);

      expect(await reader.readLocationFix(_fallback), isNull);
    });

    test('an orientation read completes without throwing', () async {
      final reader = CaptureDeviceSensorReader();
      addTearDown(reader.dispose);

      final fix = await reader.readOrientationFix(_fallback);

      // The test environment may or may not emit sensor events; either way
      // the read answers a fix or null, never an error.
      if (fix != null) {
        expect(fix.headingDegrees.isFinite, isTrue);
        expect(fix.pitchDegrees.isFinite, isTrue);
        expect(fix.rollDegrees.isFinite, isTrue);
      }
    });
  });
}
