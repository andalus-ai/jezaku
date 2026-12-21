import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart' show MissingPluginException;
import 'package:flutter_compass/flutter_compass.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:jejaku/app/utils/bounded_timers.dart';
import 'package:jejaku/features/camera/models/capture_sensor_snapshot.dart';
import 'package:jejaku/features/camera/services/capture_fix_refiner.dart';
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

  /// How long to wait for the GPS to settle before using the best fix so far.
  static const Duration locationSettleWindow = Duration(seconds: 3);

  /// Compass samples to take, and the longest to wait for them.
  static const int compassSampleTarget = 8;
  static const Duration compassSampleWindow = Duration(milliseconds: 700);

  /// Accelerometer samples to average, and the longest to wait for them.
  static const int accelerometerSampleTarget = 6;
  static const Duration accelerometerSampleWindow = Duration(milliseconds: 400);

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

      final settled = await _settleLocation();
      if (settled != null) {
        return _fillGaps(settled, fallback);
      }

      // The stream said nothing in time; ask once for a single fix.
      final position = await _timers.run(
        Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.best,
          timeLimit: const Duration(milliseconds: 1500),
        ),
        const Duration(milliseconds: 1500),
      );
      return _fillGaps(_fixFromPosition(position), fallback);
    } on MissingPluginException {
      return null;
    } on Object {
      return null;
    }
  }

  /// Listens to GPS fixes until one is as good as it will get, or the window
  /// ends, and answers the refined position. Null when no fix arrived.
  Future<CaptureLocationFix?> _settleLocation() async {
    final collector = LocationFixCollector();
    final finished = Completer<void>();
    void finish() {
      if (!finished.isCompleted) {
        finished.complete();
      }
    }

    final subscription = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.best,
        distanceFilter: 0,
      ),
    ).listen(
      (position) {
        collector.add(_fixFromPosition(position));
        if (collector.isSettled) {
          finish();
        }
      },
      onError: (Object _) => finish(),
      onDone: finish,
    );
    try {
      await _timers.run<void>(
        finished.future,
        locationSettleWindow,
        onTimeout: () {},
      );
    } finally {
      await subscription.cancel();
    }
    return collector.refined;
  }

  CaptureLocationFix _fixFromPosition(Position position) {
    final altitudeAccuracy = position.altitudeAccuracy;
    return CaptureLocationFix(
      latitude: position.latitude,
      longitude: position.longitude,
      altitudeMeters: position.altitude,
      gpsAccuracyMeters: position.accuracy,
      altitudeAccuracyMeters:
          altitudeAccuracy.isFinite && altitudeAccuracy > 0
              ? altitudeAccuracy
              : null,
    );
  }

  CaptureLocationFix _fillGaps(
    CaptureLocationFix fix,
    CaptureSensorSnapshot fallback,
  ) {
    return CaptureLocationFix(
      latitude: fix.latitude,
      longitude: fix.longitude,
      altitudeMeters: fix.altitudeMeters.isFinite
          ? fix.altitudeMeters
          : fallback.altitudeMeters,
      gpsAccuracyMeters: fix.gpsAccuracyMeters.isFinite
          ? fix.gpsAccuracyMeters
          : fallback.gpsAccuracyMeters,
      altitudeAccuracyMeters:
          fix.altitudeMeters.isFinite ? fix.altitudeAccuracyMeters : null,
    );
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
      headingDegrees: heading?.headingDegrees ?? fallback.headingDegrees,
      pitchDegrees: attitude?.pitchDegrees ?? fallback.pitchDegrees,
      rollDegrees: attitude?.rollDegrees ?? fallback.rollDegrees,
      headingSpreadDegrees: heading?.spreadDegrees,
    );
  }

  /// Samples the compass for a short moment and summarises it, so a single
  /// jumpy reading does not become the frame's direction.
  Future<HeadingEstimate?> _readCompassHeading() async {
    try {
      final stream = FlutterCompass.events;
      if (stream == null) {
        return null;
      }
      final samples = <double>[];
      final finished = Completer<void>();
      final subscription = stream.listen(
        (event) {
          final heading = event.headingForCameraMode ?? event.heading;
          if (heading != null && heading.isFinite) {
            samples.add(normalizeCompassHeading(heading));
          }
          if (samples.length >= compassSampleTarget &&
              !finished.isCompleted) {
            finished.complete();
          }
        },
        onError: (Object _) {
          if (!finished.isCompleted) {
            finished.complete();
          }
        },
        onDone: () {
          if (!finished.isCompleted) {
            finished.complete();
          }
        },
      );
      try {
        await _timers.run<void>(
          finished.future,
          compassSampleWindow,
          onTimeout: () {},
        );
      } finally {
        await subscription.cancel();
      }
      return estimateHeading(samples);
    } on MissingPluginException {
      return null;
    } on Object {
      return null;
    }
  }

  Future<({double pitchDegrees, double rollDegrees})?>
      _readAccelerometerAttitude() async {
    try {
      final samples = <({double x, double y, double z})>[];
      final finished = Completer<void>();
      final subscription = accelerometerEventStream().listen(
        (event) {
          samples.add((x: event.x, y: event.y, z: event.z));
          if (samples.length >= accelerometerSampleTarget &&
              !finished.isCompleted) {
            finished.complete();
          }
        },
        onError: (Object _) {
          if (!finished.isCompleted) {
            finished.complete();
          }
        },
        onDone: () {
          if (!finished.isCompleted) {
            finished.complete();
          }
        },
      );
      try {
        await _timers.run<void>(
          finished.future,
          accelerometerSampleWindow,
          onTimeout: () {},
        );
      } finally {
        await subscription.cancel();
      }
      final mean = meanAcceleration(samples);
      if (mean == null) {
        return null;
      }
      return attitudeFromAccelerometer(x: mean.x, y: mean.y, z: mean.z);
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
