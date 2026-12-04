import 'dart:math' as math;

import 'package:flutter/services.dart' show MissingPluginException;
import 'package:flutter_compass/flutter_compass.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:jejaku/app/utils/bounded_timers.dart';
import 'package:jejaku/features/camera/models/capture_sensor_snapshot.dart';
import 'package:sensors_plus/sensors_plus.dart';

/// The reader the capture session uses; one per provider scope so its timers
/// stop with it.
final captureDeviceSensorReaderProvider =
    Provider<CaptureDeviceSensorReader>((ref) {
  final reader = CaptureDeviceSensorReader();
  ref.onDispose(reader.dispose);
  return reader;
});

/// Reads one GPS fix and one compass/accelerometer attitude from the device,
/// each bounded by a short timeout.
///
/// Every read answers null instead of throwing when the sensor is missing,
/// switched off, denied or too slow, so the capture screen can fall back to
/// its demo readings and say so (see [captureSourceFor]).
class CaptureDeviceSensorReader {
  CaptureDeviceSensorReader({BoundedTimers? timers})
      : _timers = timers ?? BoundedTimers();

  final BoundedTimers _timers;

  /// Stops pending timeouts; futures still waiting never complete.
  void dispose() => _timers.cancelAll();

  /// The device position, asking for location permission when it was never
  /// decided. [fallback] fills an altitude or accuracy the device reports as
  /// not finite.
  Future<CaptureLocationFix?> readLocationFix(
    CaptureSensorSnapshot fallback,
  ) async {
    try {
      final serviceEnabled = await _timers.run(
        Geolocator.isLocationServiceEnabled(),
        const Duration(milliseconds: 500),
        onTimeout: () => false,
      );
      if (!serviceEnabled) {
        return null;
      }

      var permission = await _timers.run(
        Geolocator.checkPermission(),
        const Duration(milliseconds: 500),
      );
      if (permission == LocationPermission.denied) {
        permission = await _timers.run(
          Geolocator.requestPermission(),
          const Duration(seconds: 2),
        );
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return null;
      }

      final position = await _timers.run(
        Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.best,
          timeLimit: const Duration(seconds: 2),
        ),
        const Duration(seconds: 2),
      );
      return CaptureLocationFix(
        latitude: position.latitude,
        longitude: position.longitude,
        altitudeMeters: position.altitude.isFinite
            ? position.altitude
            : fallback.altitudeMeters,
        gpsAccuracyMeters: position.accuracy.isFinite
            ? position.accuracy
            : fallback.gpsAccuracyMeters,
      );
    } on MissingPluginException {
      return null;
    } on Object {
      return null;
    }
  }

  /// The device heading, pitch and roll. Null when neither the compass nor
  /// the accelerometer answered; otherwise the part that did not answer comes
  /// from [fallback].
  Future<CaptureOrientationFix?> readOrientationFix(
    CaptureSensorSnapshot fallback,
  ) async {
    final headingFuture = _readCompassHeading();
    final attitudeFuture = _readAccelerometerAttitude();
    final heading = await headingFuture;
    final attitude = await attitudeFuture;
    if (heading == null && attitude == null) {
      return null;
    }

    return CaptureOrientationFix(
      headingDegrees: heading ?? fallback.headingDegrees,
      pitchDegrees: attitude?.pitchDegrees ?? fallback.pitchDegrees,
      rollDegrees: attitude?.rollDegrees ?? fallback.rollDegrees,
    );
  }

  Future<double?> _readCompassHeading() async {
    try {
      final stream = FlutterCompass.events;
      if (stream == null) {
        return null;
      }
      final event = await _timers.run(
        stream.firstWhere(
          (event) =>
              event.headingForCameraMode != null || event.heading != null,
        ),
        const Duration(milliseconds: 300),
        onTimeout: () => CompassEvent.fromList(null),
      );
      final heading = event.headingForCameraMode ?? event.heading;
      if (heading == null || !heading.isFinite) {
        return null;
      }
      return normalizeCompassHeading(heading);
    } on MissingPluginException {
      return null;
    } on Object {
      return null;
    }
  }

  Future<({double pitchDegrees, double rollDegrees})?>
      _readAccelerometerAttitude() async {
    try {
      final event = await _timers.run(
        accelerometerEventStream().first,
        const Duration(milliseconds: 300),
      );
      return attitudeFromAccelerometer(x: event.x, y: event.y, z: event.z);
    } on MissingPluginException {
      return null;
    } on Object {
      return null;
    }
  }
}

/// A compass [value] in degrees as 0 (inclusive) to 360 (exclusive).
double normalizeCompassHeading(double value) {
  final normalized = value % 360;
  return normalized < 0 ? normalized + 360 : normalized;
}

/// Pitch and roll in degrees of a device at rest, from the gravity vector the
/// accelerometer reports along its x, y and z axes.
({double pitchDegrees, double rollDegrees}) attitudeFromAccelerometer({
  required double x,
  required double y,
  required double z,
}) {
  final pitchRadians = math.atan2(-x, math.sqrt((y * y) + (z * z)));
  final rollRadians = math.atan2(y, z);
  return (
    pitchDegrees: pitchRadians * 180 / math.pi,
    rollDegrees: rollRadians * 180 / math.pi,
  );
}

/// What the capture screen says the readings came from, depending on which of
/// the device sensors answered; [fallbackSource] when none did.
String captureSourceFor({
  required bool hasDeviceLocation,
  required bool hasDeviceOrientation,
  required String fallbackSource,
}) {
  if (hasDeviceLocation && hasDeviceOrientation) {
    return 'Device GPS + compass + accelerometer';
  }
  if (hasDeviceLocation) {
    return 'Device GPS + orientation fallback';
  }
  if (hasDeviceOrientation) {
    return 'Demo location + device compass/accelerometer';
  }
  return fallbackSource;
}
