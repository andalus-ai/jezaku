import 'dart:math' as math;

import 'ar_wmm2025_coefficients.dart';

/// How far a declination estimate can be trusted for compass work.
///
/// Thresholds follow the World Magnetic Model guidance for the horizontal
/// field intensity H: below 6000 nT compass readings have large uncertainty,
/// below 2000 nT they are not usable.
enum ARDeclinationQuality {
  /// H is at least 6000 nT.
  nominal,

  /// H is between 2000 and 6000 nT (high latitudes).
  caution,

  /// H is below 2000 nT (close to the magnetic poles).
  blackout,
}

/// The magnetic declination at one place and time, with its provenance.
///
/// Declination is the angle from true north to magnetic north, positive to
/// the east. `true heading = magnetic heading + declination`.
class ARMagneticDeclination {
  const ARMagneticDeclination({
    required this.degrees,
    required this.horizontalIntensityNanoTesla,
    required this.uncertaintyDegrees,
    required this.quality,
    required this.model,
    required this.modelEpoch,
    required this.decimalYear,
  });

  /// Declination in degrees, positive east, in (-180, 180].
  final double degrees;

  /// Horizontal field intensity in nanotesla.
  final double horizontalIntensityNanoTesla;

  /// 1-sigma style model uncertainty for the declination in degrees. It covers
  /// the model only; it does not include the phone's compass error.
  final double uncertaintyDegrees;

  final ARDeclinationQuality quality;

  /// Model name, e.g. `WMM-2025`. Persist it with any corrected heading.
  final String model;

  /// Epoch of [model] as a decimal year.
  final double modelEpoch;

  /// The decimal year the estimate was computed for.
  final double decimalYear;

  /// True when the estimate may be applied to a compass heading.
  bool get isUsable => quality == ARDeclinationQuality.nominal;

  /// Converts a magnetic-north heading to a true-north heading in [0, 360).
  double toTrueHeading(double magneticHeadingDegrees) =>
      normalizeHeadingDegrees(magneticHeadingDegrees + degrees);

  /// Converts a true-north heading to a magnetic-north heading in [0, 360).
  double toMagneticHeading(double trueHeadingDegrees) =>
      normalizeHeadingDegrees(trueHeadingDegrees - degrees);

  Map<String, Object?> toMap() => <String, Object?>{
        'degrees': degrees,
        'horizontalIntensityNanoTesla': horizontalIntensityNanoTesla,
        'uncertaintyDegrees': uncertaintyDegrees,
        'quality': quality.name,
        'model': model,
        'modelEpoch': modelEpoch,
        'decimalYear': decimalYear,
      };

  @override
  String toString() => 'ARMagneticDeclination(${degrees.toStringAsFixed(2)}° '
      '±${uncertaintyDegrees.toStringAsFixed(2)}°, ${quality.name}, $model)';
}

/// Normalizes an angle in degrees into [0, 360).
double normalizeHeadingDegrees(double degrees) {
  final wrapped = degrees % 360.0;
  // `%` can return 360 only through rounding of tiny negative numbers.
  return wrapped >= 360.0 ? 0.0 : wrapped;
}

/// Offline magnetic declination from the NOAA/BGS World Magnetic Model 2025.
///
/// The model is valid from 2025.0 to 2030.0. Outside that window, at the
/// geographic poles, or for invalid input, [estimate] returns null instead of
/// guessing; callers should then keep the heading uncorrected and say so.
class ARMagneticDeclinationModel {
  const ARMagneticDeclinationModel._();

  /// The bundled model.
  static const ARMagneticDeclinationModel wmm2025 =
      ARMagneticDeclinationModel._();

  static const String modelName = 'WMM-2025';
  static const double epoch = wmm2025Epoch;

  /// Length of the validity window in years.
  static const double validityYears = 5.0;

  /// Latitudes closer than this to a geographic pole are rejected because the
  /// field components are singular there and the compass is useless anyway.
  static const double maxAbsLatitudeDegrees = 89.9;

  static const double _semiMajorKm = 6378.137;
  static const double _flattening = 1 / 298.257223563;
  static const double _referenceRadiusKm = 6371.2;
  static const int _maxDegree = 12;

  // Declination model error: sqrt(E0^2 + (E1 / H)^2), WMM2025 report values.
  static const double _errorFloorDegrees = 0.26;
  static const double _errorFieldTermNanoTesla = 5417.0;

  static const double _blackoutNanoTesla = 2000.0;
  static const double _cautionNanoTesla = 6000.0;

  /// Converts [at] to a decimal year in UTC.
  static double decimalYear(DateTime at) {
    final utc = at.toUtc();
    final start = DateTime.utc(utc.year);
    final end = DateTime.utc(utc.year + 1);
    return utc.year +
        utc.difference(start).inMicroseconds /
            end.difference(start).inMicroseconds;
  }

  /// Whether [at] lies inside the model's validity window.
  static bool isValidAt(DateTime at) {
    final year = decimalYear(at);
    return year >= epoch && year < epoch + validityYears;
  }

  /// Estimates the declination at [latitude]/[longitude] (WGS84 degrees) and
  /// [at]. [altitudeMeters] is height above the ellipsoid; it barely matters
  /// for declination, so the default of sea level is fine for phones.
  ///
  /// Returns null when the input is not finite or out of range, when [at] is
  /// outside the validity window, or within 0.1° of a geographic pole.
  ARMagneticDeclination? estimate({
    required double latitude,
    required double longitude,
    required DateTime at,
    double altitudeMeters = 0,
  }) {
    if (!latitude.isFinite ||
        !longitude.isFinite ||
        !altitudeMeters.isFinite ||
        latitude.abs() > maxAbsLatitudeDegrees ||
        longitude < -180 ||
        longitude > 180 ||
        altitudeMeters < -1000 ||
        altitudeMeters > 100000) {
      return null;
    }
    final year = decimalYear(at);
    if (year < epoch || year >= epoch + validityYears) {
      return null;
    }
    final field = _field(
      latitude: latitude,
      longitude: longitude,
      altitudeKm: altitudeMeters / 1000.0,
      yearsSinceEpoch: year - epoch,
    );
    final h = field.horizontal;
    final quality = h < _blackoutNanoTesla
        ? ARDeclinationQuality.blackout
        : h < _cautionNanoTesla
            ? ARDeclinationQuality.caution
            : ARDeclinationQuality.nominal;
    final ratio = _errorFieldTermNanoTesla / h;
    return ARMagneticDeclination(
      degrees: field.declinationDegrees,
      horizontalIntensityNanoTesla: h,
      uncertaintyDegrees: math.sqrt(
        _errorFloorDegrees * _errorFloorDegrees + ratio * ratio,
      ),
      quality: quality,
      model: modelName,
      modelEpoch: epoch,
      decimalYear: year,
    );
  }

  static ({double declinationDegrees, double horizontal}) _field({
    required double latitude,
    required double longitude,
    required double altitudeKm,
    required double yearsSinceEpoch,
  }) {
    const n = _maxDegree;
    final g = List<List<double>>.generate(
      n + 1,
      (_) => List<double>.filled(n + 1, 0),
    );
    final h = List<List<double>>.generate(
      n + 1,
      (_) => List<double>.filled(n + 1, 0),
    );
    for (var i = 0; i < wmm2025Coefficients.length; i += 6) {
      final degree = wmm2025Coefficients[i].toInt();
      final order = wmm2025Coefficients[i + 1].toInt();
      g[degree][order] = wmm2025Coefficients[i + 2] +
          yearsSinceEpoch * wmm2025Coefficients[i + 4];
      h[degree][order] = wmm2025Coefficients[i + 3] +
          yearsSinceEpoch * wmm2025Coefficients[i + 5];
    }

    // Geodetic to geocentric spherical coordinates.
    const e2 = _flattening * (2 - _flattening);
    final phi = latitude * math.pi / 180.0;
    final lambda = longitude * math.pi / 180.0;
    final sinPhi = math.sin(phi);
    final cosPhi = math.cos(phi);
    final primeVertical = _semiMajorKm / math.sqrt(1 - e2 * sinPhi * sinPhi);
    final p = (primeVertical + altitudeKm) * cosPhi;
    final z = (primeVertical * (1 - e2) + altitudeKm) * sinPhi;
    final radius = math.sqrt(p * p + z * z);
    final geocentricLatitude = math.asin(z / radius);
    final theta = math.pi / 2 - geocentricLatitude;
    final cosTheta = math.cos(theta);
    final sinTheta = math.sin(theta);

    // Schmidt semi-normalised associated Legendre functions and their
    // derivatives with respect to colatitude.
    final leg = List<List<double>>.generate(
      n + 1,
      (_) => List<double>.filled(n + 1, 0),
    );
    final dLeg = List<List<double>>.generate(
      n + 1,
      (_) => List<double>.filled(n + 1, 0),
    );
    leg[0][0] = 1;
    for (var degree = 1; degree <= n; degree++) {
      for (var order = 0; order <= degree; order++) {
        if (order == degree) {
          if (degree == 1) {
            leg[1][1] = sinTheta;
            dLeg[1][1] = cosTheta;
          } else {
            final f = math.sqrt((2 * degree - 1) / (2 * degree));
            leg[degree][degree] = f * sinTheta * leg[degree - 1][degree - 1];
            dLeg[degree][degree] = f *
                (cosTheta * leg[degree - 1][degree - 1] +
                    sinTheta * dLeg[degree - 1][degree - 1]);
          }
        } else {
          final a = (2 * degree - 1) /
              math.sqrt(degree * degree - order * order);
          var value = a * cosTheta * leg[degree - 1][order];
          var derivative = a *
              (cosTheta * dLeg[degree - 1][order] -
                  sinTheta * leg[degree - 1][order]);
          if (degree - 2 >= order) {
            final b = math.sqrt(
              ((degree - 1) * (degree - 1) - order * order) /
                  (degree * degree - order * order),
            );
            value -= b * leg[degree - 2][order];
            derivative -= b * dLeg[degree - 2][order];
          }
          leg[degree][order] = value;
          dLeg[degree][order] = derivative;
        }
      }
    }

    // Spherical harmonic synthesis of the field in geocentric components.
    var br = 0.0;
    var bt = 0.0;
    var bp = 0.0;
    final ratio = _referenceRadiusKm / radius;
    for (var degree = 1; degree <= n; degree++) {
      final scale = math.pow(ratio, degree + 2).toDouble();
      for (var order = 0; order <= degree; order++) {
        final cosM = math.cos(order * lambda);
        final sinM = math.sin(order * lambda);
        final c = g[degree][order] * cosM + h[degree][order] * sinM;
        final s = g[degree][order] * sinM - h[degree][order] * cosM;
        br += scale * (degree + 1) * c * leg[degree][order];
        bt -= scale * c * dLeg[degree][order];
        bp += scale * order * s * leg[degree][order];
      }
    }
    bp /= sinTheta;

    // Rotate into the local geodetic frame.
    final psi = phi - geocentricLatitude;
    final x = -bt * math.cos(psi) - br * math.sin(psi);
    final y = bp;
    return (
      declinationDegrees: math.atan2(y, x) * 180.0 / math.pi,
      horizontal: math.sqrt(x * x + y * y),
    );
  }
}
