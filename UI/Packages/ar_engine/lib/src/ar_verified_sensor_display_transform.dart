import 'ar_display_orientation.dart';
import 'ar_sensor_observation.dart';
import 'ar_sensor_coordinate_transform.dart';
import 'models/ar_vector3.dart';

/// One physically verified mapping for a specific display orientation.
class ARVerifiedDisplayOrientationMapping {
  const ARVerifiedDisplayOrientationMapping({
    required this.orientation,
    required this.transform,
  });
  final ARDisplayOrientation orientation;
  final ARSensorCoordinateTransform transform;
}

/// Device-specific, evidence-backed sensor-to-display transform profile.
///
/// Profiles are never auto-discovered. Callers supply exact platform, device,
/// sensor-frame and orientation-source identities. The evidence reference
/// identifies an external fixture or validation record; the engine does not
/// independently audit that evidence.
class ARVerifiedSensorDisplayTransformProfile {
  ARVerifiedSensorDisplayTransformProfile({
    required this.platformId,
    required this.deviceModelId,
    required this.sensorFrameId,
    required this.displayFrameId,
    required this.orientationSource,
    required this.evidenceReference,
    required this.verifiedAt,
    required List<ARVerifiedDisplayOrientationMapping> mappings,
    this.displayId,
  }) : mappings = List<ARVerifiedDisplayOrientationMapping>.unmodifiable(mappings) {
    if (platformId.trim().isEmpty ||
        deviceModelId.trim().isEmpty ||
        sensorFrameId.trim().isEmpty ||
        displayFrameId.trim().isEmpty ||
        orientationSource.trim().isEmpty ||
        evidenceReference.trim().isEmpty ||
        mappings.isEmpty) {
      throw ArgumentError('Verified display profile metadata is required.');
    }
    final orientations = <ARDisplayOrientation>{};
    for (final mapping in this.mappings) {
      if (mapping.orientation == ARDisplayOrientation.unknown ||
          !orientations.add(mapping.orientation) ||
          mapping.transform.sourceFrameId != sensorFrameId ||
          mapping.transform.targetFrameId != displayFrameId) {
        throw ArgumentError('Invalid or duplicate display orientation mapping.');
      }
    }
  }

  final String platformId;
  final String deviceModelId;
  final String sensorFrameId;
  final String displayFrameId;
  /// Exact display identity; null matches only a null observation identity.
  final String? displayId;
  /// Exact adapter source, e.g. a native orientation API identifier.
  final String orientationSource;
  final String evidenceReference;
  final DateTime verifiedAt;
  final List<ARVerifiedDisplayOrientationMapping> mappings;

  /// Returns null unless every identity and freshness check matches exactly.
  ///
  /// No inference is made from OS family, frame prefixes, display rotation
  /// integers, or a similar device model.
  ARSensorCoordinateTransform? resolve({
    required String platformId,
    required String deviceModelId,
    required ARSensorObservation observation,
    required DateTime now,
    required Duration maxOrientationAge,
  }) {
    final display = observation.displayOrientation;
    if (platformId != this.platformId ||
        deviceModelId != this.deviceModelId ||
        observation.coordinateFrameId != sensorFrameId ||
        display == null ||
        !display.hasKnownOrientation ||
        display.source != orientationSource ||
        display.displayId != displayId ||
        !display.isFreshAt(now, maxAge: maxOrientationAge)) {
      return null;
    }
    for (final mapping in mappings) {
      if (mapping.orientation == display.orientation) return mapping.transform;
    }
    return null;
  }

  /// Applies a resolved mapping and labels the result with the target frame.
  ARSensorObservation? transformObservation({
    required String platformId,
    required String deviceModelId,
    required ARSensorObservation observation,
    required DateTime now,
    required Duration maxOrientationAge,
  }) {
    final transform = resolve(
      platformId: platformId,
      deviceModelId: deviceModelId,
      observation: observation,
      now: now,
      maxOrientationAge: maxOrientationAge,
    );
    if (transform == null) return null;
    final vector = transform.transformVector(ARVector3(observation.x, observation.y, observation.z));
    return ARSensorObservation(
      kind: observation.kind,
      observedAt: observation.observedAt,
      x: vector.x,
      y: vector.y,
      z: vector.z,
      unit: observation.unit,
      accuracy: observation.accuracy,
      sourceTimestampNanos: observation.sourceTimestampNanos,
      coordinateFrameId: displayFrameId,
      displayOrientation: observation.displayOrientation,
    );
  }
}
