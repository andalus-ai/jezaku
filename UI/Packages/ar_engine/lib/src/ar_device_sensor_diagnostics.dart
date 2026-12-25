import 'geospatial/ar_sensor_fusion.dart';

/// Hardware sensor families that can contribute to spatial orientation.
enum ARDeviceSensorKind {
  accelerometer,
  gyroscope,
  magnetometer,
  rotationVector,
  gameRotationVector,
  deviceMotion,
  locationHeading,
  relativeAltimeter,
}

/// Whether a platform adapter positively discovered a sensor capability.
enum ARDeviceSensorAvailability { available, unavailable, unknown }

/// Privacy-minimized hardware availability diagnostics.
///
/// Availability means only that the platform reports the sensor/API as
/// present. It does not mean that samples are currently flowing, calibrated,
/// accurate, permission-authorized, or suitable for a precision workflow.
class ARDeviceSensorDiagnostics {
  const ARDeviceSensorDiagnostics({
    required this.provider,
    required this.observedAt,
    this.sensors = const <ARDeviceSensorKind, ARDeviceSensorAvailability>{},
    this.headingReference = ARHeadingReference.unknown,
    this.calibrationPhase = ARSensorCalibrationPhase.unknown,
  });

  /// Native provider identifier, e.g. `arcore` or `arkit`.
  final String provider;

  /// When the capability snapshot was collected (UTC).
  final DateTime observedAt;

  /// Sparse, typed capability map. Missing entries remain unknown.
  final Map<ARDeviceSensorKind, ARDeviceSensorAvailability> sensors;

  /// Platform compass north reference. Native availability probes do not
  /// establish this; it remains unknown until device verification.
  final ARHeadingReference headingReference;

  /// Calibration quality is not inferred from hardware presence.
  final ARSensorCalibrationPhase calibrationPhase;

  ARDeviceSensorAvailability availabilityOf(ARDeviceSensorKind kind) =>
      sensors[kind] ?? ARDeviceSensorAvailability.unknown;

  bool get hasAnyOrientationSensor => <ARDeviceSensorKind>[
        ARDeviceSensorKind.accelerometer,
        ARDeviceSensorKind.gyroscope,
        ARDeviceSensorKind.magnetometer,
        ARDeviceSensorKind.rotationVector,
        ARDeviceSensorKind.gameRotationVector,
        ARDeviceSensorKind.deviceMotion,
        ARDeviceSensorKind.locationHeading,
      ].any((kind) => availabilityOf(kind) == ARDeviceSensorAvailability.available);

  Map<String, Object?> toMap() => <String, Object?>{
        'provider': provider,
        'observedAtEpochMillis': observedAt.toUtc().millisecondsSinceEpoch,
        'sensors': <String, Object?>{
          for (final entry in sensors.entries)
            entry.key.name: entry.value.name,
        },
        'headingReference': headingReference.name,
        'calibrationPhase': calibrationPhase.name,
      };

  factory ARDeviceSensorDiagnostics.fromMap(
    Map<dynamic, dynamic>? map, {
    String fallbackProvider = 'unknown',
    DateTime? fallbackObservedAt,
  }) {
    if (map == null) {
      return ARDeviceSensorDiagnostics(
        provider: fallbackProvider,
        observedAt: (fallbackObservedAt ?? DateTime.now()).toUtc(),
      );
    }
    final rawSensors = map['sensors'];
    final sensors = <ARDeviceSensorKind, ARDeviceSensorAvailability>{};
    if (rawSensors is Map) {
      for (final kind in ARDeviceSensorKind.values) {
        // The map is sparse: a kind the platform did not report stays absent
        // (availabilityOf() answers unknown for it).
        if (!rawSensors.containsKey(kind.name)) continue;
        final raw = rawSensors[kind.name];
        sensors[kind] = ARDeviceSensorAvailability.values.firstWhere(
          (value) => value.name == raw,
          orElse: () => ARDeviceSensorAvailability.unknown,
        );
      }
    }
    final rawTime = map['observedAtEpochMillis'];
    final observedAt = rawTime is num
        ? DateTime.fromMillisecondsSinceEpoch(rawTime.toInt(), isUtc: true)
        : DateTime.tryParse(rawTime?.toString() ?? '')?.toUtc() ??
            (fallbackObservedAt ?? DateTime.now()).toUtc();
    return ARDeviceSensorDiagnostics(
      provider: map['provider'] is String
          ? map['provider'] as String
          : fallbackProvider,
      observedAt: observedAt,
      sensors: sensors,
      headingReference: ARHeadingReference.values.firstWhere(
        (value) => value.name == map['headingReference'],
        orElse: () => ARHeadingReference.unknown,
      ),
      calibrationPhase: ARSensorCalibrationPhase.values.firstWhere(
        (value) => value.name == map['calibrationPhase'],
        orElse: () => ARSensorCalibrationPhase.unknown,
      ),
    );
  }
}
