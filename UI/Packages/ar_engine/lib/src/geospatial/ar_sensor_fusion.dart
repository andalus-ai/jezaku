import 'dart:math' as math;

/// North reference for a measured heading.
///
/// [unknown] must never be treated as magnetic or true north. Grid north is
/// local-map north and requires a separately documented grid convergence.
enum ARHeadingReference { trueNorth, magneticNorth, gridNorth, unknown }

/// A heading observation with explicit reference, provenance and uncertainty.
class ARHeadingObservation {
  ARHeadingObservation({
    required double headingDegrees,
    required this.reference,
    required this.source,
    required DateTime observedAt,
    this.uncertaintyDegrees,
    this.declinationModel,
  })  : headingDegrees = normalizeARHeading(headingDegrees),
        observedAt = observedAt.toUtc() {
    if (!headingDegrees.isFinite) {
      throw ArgumentError.value(headingDegrees, 'headingDegrees', 'Must be finite.');
    }
    if (source.trim().isEmpty) {
      throw ArgumentError.value(source, 'source', 'Must not be blank.');
    }
    _validateUncertainty(uncertaintyDegrees, 'uncertaintyDegrees');
    if (declinationModel != null && declinationModel!.trim().isEmpty) {
      throw ArgumentError.value(declinationModel, 'declinationModel', 'Must not be blank.');
    }
  }

  final double headingDegrees;
  final ARHeadingReference reference;
  final String source;
  final DateTime observedAt;
  final double? uncertaintyDegrees;

  /// Model identifier only when a magnetic-to-true correction was applied.
  final String? declinationModel;

  bool get hasKnownReference => reference != ARHeadingReference.unknown;

  /// Converts magnetic to true north only with a usable WMM estimate.
  ARHeadingObservation? toTrueNorth({
    required double declinationDegrees,
    required String model,
    required double modelUncertaintyDegrees,
  }) {
    if (reference != ARHeadingReference.magneticNorth ||
        !declinationDegrees.isFinite ||
        model.trim().isEmpty ||
        !modelUncertaintyDegrees.isFinite ||
        modelUncertaintyDegrees < 0) {
      return null;
    }
    final correctedUncertainty = uncertaintyDegrees == null
        ? null
        : uncertaintyDegrees! + modelUncertaintyDegrees;
    return ARHeadingObservation(
      headingDegrees: headingDegrees + declinationDegrees,
      reference: ARHeadingReference.trueNorth,
      source: source,
      observedAt: observedAt,
      uncertaintyDegrees: correctedUncertainty,
      declinationModel: model,
    );
  }

  Map<String, Object?> toMap() => <String, Object?>{
        'headingDegrees': headingDegrees,
        'reference': reference.name,
        'source': source,
        'observedAt': observedAt.toIso8601String(),
        'uncertaintyDegrees': uncertaintyDegrees,
        'declinationModel': declinationModel,
      };

  factory ARHeadingObservation.fromMap(Map<dynamic, dynamic> map) {
    return ARHeadingObservation(
      headingDegrees: (map['headingDegrees'] as num).toDouble(),
      reference: _enumValue(ARHeadingReference.values, map['reference']) ??
          ARHeadingReference.unknown,
      source: map['source'] as String,
      observedAt: DateTime.parse(map['observedAt'] as String),
      uncertaintyDegrees: (map['uncertaintyDegrees'] as num?)?.toDouble(),
      declinationModel: map['declinationModel'] as String?,
    );
  }
}

/// Altitude reference/datum. Unknown is intentionally not a conversion target.
enum ARAltitudeDatum {
  wgs84Ellipsoid,
  orthometricMeanSeaLevel,
  relativeToGround,
  unknown,
}

/// Altitude with explicit datum and independent vertical uncertainty.
class ARAltitudeObservation {
  ARAltitudeObservation({
    required this.meters,
    required this.datum,
    required this.source,
    required DateTime observedAt,
    this.verticalUncertaintyMeters,
  }) : observedAt = observedAt.toUtc() {
    if (!meters.isFinite) {
      throw ArgumentError.value(meters, 'meters', 'Must be finite.');
    }
    if (source.trim().isEmpty) {
      throw ArgumentError.value(source, 'source', 'Must not be blank.');
    }
    _validateUncertainty(verticalUncertaintyMeters, 'verticalUncertaintyMeters');
  }

  final double meters;
  final ARAltitudeDatum datum;
  final String source;
  final DateTime observedAt;
  final double? verticalUncertaintyMeters;

  /// Values are directly comparable only when both share a known datum.
  bool canCompareDirectlyWith(ARAltitudeObservation other) =>
      datum != ARAltitudeDatum.unknown && datum == other.datum;

  /// Deliberately no implicit ellipsoid/geoid/ground conversion is provided.
  Map<String, Object?> toMap() => <String, Object?>{
        'meters': meters,
        'datum': datum.name,
        'source': source,
        'observedAt': observedAt.toIso8601String(),
        'verticalUncertaintyMeters': verticalUncertaintyMeters,
      };

  factory ARAltitudeObservation.fromMap(Map<dynamic, dynamic> map) {
    return ARAltitudeObservation(
      meters: (map['meters'] as num).toDouble(),
      datum: _enumValue(ARAltitudeDatum.values, map['datum']) ??
          ARAltitudeDatum.unknown,
      source: map['source'] as String,
      observedAt: DateTime.parse(map['observedAt'] as String),
      verticalUncertaintyMeters:
          (map['verticalUncertaintyMeters'] as num?)?.toDouble(),
    );
  }
}

enum ARSensorCalibrationPhase {
  uncalibrated,
  calibrating,
  calibrated,
  degraded,
  unknown,
}

/// Timestamped calibration evidence for a sensor or sensor subsystem.
class ARSensorCalibration {
  ARSensorCalibration({
    required this.phase,
    required this.source,
    required DateTime observedAt,
    DateTime? expiresAt,
    this.detail,
  })  : observedAt = observedAt.toUtc(),
        expiresAt = expiresAt?.toUtc() {
    if (source.trim().isEmpty) {
      throw ArgumentError.value(source, 'source', 'Must not be blank.');
    }
    if (detail != null && detail!.trim().isEmpty) {
      throw ArgumentError.value(detail, 'detail', 'Must not be blank.');
    }
    if (this.expiresAt != null && this.expiresAt!.isBefore(this.observedAt)) {
      throw ArgumentError.value(expiresAt, 'expiresAt', 'Must not precede observedAt.');
    }
  }

  final ARSensorCalibrationPhase phase;
  final String source;
  final DateTime observedAt;
  final DateTime? expiresAt;
  final String? detail;

  bool isUsableAt(DateTime now, {Duration maxAge = const Duration(minutes: 10)}) {
    if (maxAge < Duration.zero) {
      throw ArgumentError.value(maxAge, 'maxAge', 'Must not be negative.');
    }
    final instant = now.toUtc();
    final age = instant.difference(observedAt);
    return phase == ARSensorCalibrationPhase.calibrated &&
        !age.isNegative &&
        age <= maxAge &&
        (expiresAt == null || !instant.isAfter(expiresAt!));
  }

  Map<String, Object?> toMap() => <String, Object?>{
        'phase': phase.name,
        'source': source,
        'observedAt': observedAt.toIso8601String(),
        'expiresAt': expiresAt?.toIso8601String(),
        'detail': detail,
      };

  factory ARSensorCalibration.fromMap(Map<dynamic, dynamic> map) =>
      ARSensorCalibration(
        phase: _enumValue(ARSensorCalibrationPhase.values, map['phase']) ??
            ARSensorCalibrationPhase.unknown,
        source: map['source'] as String,
        observedAt: DateTime.parse(map['observedAt'] as String),
        expiresAt: map['expiresAt'] == null
            ? null
            : DateTime.parse(map['expiresAt'] as String),
        detail: map['detail'] as String?,
      );
}

enum ARHeadingFusionReason {
  accepted,
  noObservations,
  unknownReference,
  mixedReferences,
  staleObservation,
  futureObservation,
  excessiveTimeSkew,
  missingUncertainty,
  excessiveDisagreement,
}

/// Conservative circular fusion result. The uncertainty never becomes
/// smaller than the largest input uncertainty.
class ARHeadingFusionAssessment {
  const ARHeadingFusionAssessment({
    required this.reason,
    this.headingDegrees,
    this.reference = ARHeadingReference.unknown,
    this.uncertaintyDegrees,
    this.observationCount = 0,
  });

  final ARHeadingFusionReason reason;
  final double? headingDegrees;
  final ARHeadingReference reference;
  final double? uncertaintyDegrees;
  final int observationCount;

  bool get isUsable => reason == ARHeadingFusionReason.accepted;
}

/// Timestamp-aware, fail-closed circular heading fusion.
///
/// This helper does not infer a heading reference, estimate declination, or
/// claim statistical independence between sensors. It refuses mixed-reference,
/// stale/future, poorly synchronized, uncertain, or disagreeing inputs.
class ARHeadingFusion {
  const ARHeadingFusion();

  ARHeadingFusionAssessment assess(
    List<ARHeadingObservation> observations, {
    required DateTime now,
    Duration maxAge = const Duration(seconds: 2),
    Duration maxTimeSkew = const Duration(milliseconds: 500),
    double maxDisagreementDegrees = 15,
  }) {
    if (observations.isEmpty) {
      return const ARHeadingFusionAssessment(reason: ARHeadingFusionReason.noObservations);
    }
    if (maxAge < Duration.zero || maxTimeSkew < Duration.zero ||
        !maxDisagreementDegrees.isFinite ||
        maxDisagreementDegrees < 0 || maxDisagreementDegrees > 180) {
      throw ArgumentError('Fusion limits must be non-negative and finite.');
    }
    final reference = observations.first.reference;
    if (reference == ARHeadingReference.unknown) {
      return _rejected(ARHeadingFusionReason.unknownReference, observations.length);
    }
    if (observations.any((item) => item.reference != reference)) {
      return _rejected(ARHeadingFusionReason.mixedReferences, observations.length);
    }
    final instant = now.toUtc();
    for (final item in observations) {
      final age = instant.difference(item.observedAt);
      if (age.isNegative) {
        return _rejected(ARHeadingFusionReason.futureObservation, observations.length);
      }
      if (age > maxAge) {
        return _rejected(ARHeadingFusionReason.staleObservation, observations.length);
      }
      if (item.uncertaintyDegrees == null) {
        return _rejected(ARHeadingFusionReason.missingUncertainty, observations.length);
      }
    }
    final times = observations.map((item) => item.observedAt).toList()..sort();
    if (times.last.difference(times.first) > maxTimeSkew) {
      return _rejected(ARHeadingFusionReason.excessiveTimeSkew, observations.length);
    }

    var sinSum = 0.0;
    var cosSum = 0.0;
    var largestInputUncertainty = 0.0;
    for (final item in observations) {
      final radians = item.headingDegrees * math.pi / 180;
      final uncertainty = item.uncertaintyDegrees!;
      largestInputUncertainty = math.max(largestInputUncertainty, uncertainty).toDouble();
      final weight = 1 / math.max(uncertainty * uncertainty, 1e-6);
      sinSum += math.sin(radians) * weight;
      cosSum += math.cos(radians) * weight;
    }
    if (sinSum.abs() < 1e-12 && cosSum.abs() < 1e-12) {
      return _rejected(ARHeadingFusionReason.excessiveDisagreement, observations.length);
    }
    final mean = normalizeARHeading(math.atan2(sinSum, cosSum) * 180 / math.pi);
    final maxResidual = observations
        .map((item) => angularDistanceDegrees(item.headingDegrees, mean))
        .fold<double>(0, (maxValue, value) => math.max(maxValue, value).toDouble());
    if (maxResidual > maxDisagreementDegrees) {
      return _rejected(ARHeadingFusionReason.excessiveDisagreement, observations.length);
    }
    return ARHeadingFusionAssessment(
      reason: ARHeadingFusionReason.accepted,
      headingDegrees: mean,
      reference: reference,
      uncertaintyDegrees: math.max(largestInputUncertainty, maxResidual).toDouble(),
      observationCount: observations.length,
    );
  }

  ARHeadingFusionAssessment _rejected(ARHeadingFusionReason reason, int count) =>
      ARHeadingFusionAssessment(reason: reason, observationCount: count);
}

double normalizeARHeading(double degrees) {
  if (!degrees.isFinite) {
    throw ArgumentError.value(degrees, 'degrees', 'Must be finite.');
  }
  final value = degrees % 360;
  if (value < 0) return value + 360;
  // Avoid representing a tiny negative angle as 359.999... after wrapping.
  return value >= 360 - 1e-10 ? 0 : value;
}

double angularDistanceDegrees(double a, double b) {
  final difference = (normalizeARHeading(a) - normalizeARHeading(b)).abs();
  return math.min(difference, 360 - difference);
}

void _validateUncertainty(double? value, String name) {
  if (value != null && (!value.isFinite || value < 0)) {
    throw ArgumentError.value(value, name, 'Must be finite and non-negative.');
  }
}

T? _enumValue<T extends Enum>(List<T> values, Object? name) {
  if (name is! String) return null;
  for (final value in values) {
    if (value.name == name) return value;
  }
  return null;
}
