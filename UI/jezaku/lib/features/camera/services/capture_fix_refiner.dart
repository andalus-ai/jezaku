import 'dart:math' as math;

import 'package:jejaku/features/camera/models/capture_sensor_snapshot.dart';

/// Collects GPS fixes while the phone settles and picks the one position the
/// capture should use.
///
/// One GPS fix can be a few metres off, and the first fixes after a cold
/// start are often much worse than the fixes a second later. This keeps the
/// best fix, averages it only with fixes that agree with it, and reports the
/// *best* single accuracy rather than a smaller number: consecutive fixes share
/// most of their error, so averaging them does not make the position that much
/// better and the reported accuracy must not claim it does.
class LocationFixCollector {
  LocationFixCollector({
    this.targetAccuracyMeters = 3,
    this.maxFixes = 12,
  });

  /// Once a fix is this good, waiting longer will not help.
  final double targetAccuracyMeters;

  /// Older fixes are dropped first.
  final int maxFixes;

  /// Accuracy reported for a fix that did not say, so it never beats a fix
  /// that did.
  static const double unknownAccuracyMeters = 100;

  final List<CaptureLocationFix> _fixes = <CaptureLocationFix>[];

  int get length => _fixes.length;

  /// Adds [fix]; fixes without a usable position are ignored.
  void add(CaptureLocationFix fix) {
    if (!fix.latitude.isFinite ||
        !fix.longitude.isFinite ||
        fix.latitude.abs() > 90 ||
        fix.longitude.abs() > 180) {
      return;
    }
    _fixes.add(_withKnownAccuracy(fix));
    if (_fixes.length > maxFixes) {
      _fixes.removeAt(0);
    }
  }

  /// True once the best fix is at least as good as [targetAccuracyMeters].
  bool get isSettled {
    final best = _best;
    return best != null && best.gpsAccuracyMeters <= targetAccuracyMeters;
  }

  /// The refined position, or null when no usable fix arrived.
  CaptureLocationFix? get refined {
    final best = _best;
    if (best == null) {
      return null;
    }

    final bestAccuracy = best.gpsAccuracyMeters;
    final accuracyLimit = math.max(bestAccuracy * 1.5, bestAccuracy + 2);
    final distanceLimit = math.max(bestAccuracy * 2, 5.0);
    final agreeing = [
      for (final fix in _fixes)
        if (fix.gpsAccuracyMeters <= accuracyLimit &&
            fixDistanceMeters(best, fix) <= distanceLimit)
          fix,
    ];

    var weightSum = 0.0;
    var latitude = 0.0;
    var longitude = 0.0;
    for (final fix in agreeing) {
      final weight = 1 / (fix.gpsAccuracyMeters * fix.gpsAccuracyMeters);
      weightSum += weight;
      latitude += fix.latitude * weight;
      longitude += fix.longitude * weight;
    }

    // Altitude is averaged on its own weights, because a fix can be good
    // horizontally and poor vertically.
    var altitudeWeightSum = 0.0;
    var altitude = 0.0;
    double? altitudeAccuracy;
    for (final fix in agreeing) {
      if (!fix.altitudeMeters.isFinite) {
        continue;
      }
      final accuracy = fix.altitudeAccuracyMeters;
      final usable = accuracy != null && accuracy.isFinite && accuracy > 0;
      final weight = usable ? 1 / (accuracy * accuracy) : 1e-6;
      altitudeWeightSum += weight;
      altitude += fix.altitudeMeters * weight;
      if (usable) {
        altitudeAccuracy = altitudeAccuracy == null
            ? accuracy
            : math.min(altitudeAccuracy, accuracy);
      }
    }

    return CaptureLocationFix(
      latitude: latitude / weightSum,
      longitude: longitude / weightSum,
      altitudeMeters:
          altitudeWeightSum == 0 ? best.altitudeMeters : altitude / altitudeWeightSum,
      gpsAccuracyMeters: bestAccuracy,
      altitudeAccuracyMeters: altitudeAccuracy,
    );
  }

  CaptureLocationFix? get _best {
    CaptureLocationFix? best;
    for (final fix in _fixes) {
      // Later fixes win a tie: they are the more recent.
      if (best == null || fix.gpsAccuracyMeters <= best.gpsAccuracyMeters) {
        best = fix;
      }
    }
    return best;
  }

  static CaptureLocationFix _withKnownAccuracy(CaptureLocationFix fix) {
    final accuracy = fix.gpsAccuracyMeters;
    if (accuracy.isFinite && accuracy > 0) {
      return fix;
    }
    return CaptureLocationFix(
      latitude: fix.latitude,
      longitude: fix.longitude,
      altitudeMeters: fix.altitudeMeters,
      gpsAccuracyMeters: unknownAccuracyMeters,
      altitudeAccuracyMeters: fix.altitudeAccuracyMeters,
    );
  }
}

/// Metres between two fixes, close enough for fixes a few metres apart.
double fixDistanceMeters(CaptureLocationFix a, CaptureLocationFix b) {
  const metresPerDegree = 111320.0;
  final dLat = (b.latitude - a.latitude) * metresPerDegree;
  final dLon = (b.longitude - a.longitude) *
      metresPerDegree *
      math.cos(a.latitude * math.pi / 180);
  return math.sqrt(dLat * dLat + dLon * dLon);
}

/// The compass heading summarised from several samples.
class HeadingEstimate {
  const HeadingEstimate({
    required this.headingDegrees,
    required this.spreadDegrees,
    required this.sampleCount,
  });

  /// 0 (inclusive) to 360 (exclusive).
  final double headingDegrees;

  /// Circular standard deviation of the samples that were kept, in degrees.
  /// Null with a single sample, which says nothing about stability.
  final double? spreadDegrees;

  final int sampleCount;
}

/// Summarises compass [samples] (degrees) as a circular mean.
///
/// The heading wraps at 360, so a plain average of 359 and 1 would point
/// south. Samples more than [outlierDegrees] from the first mean are dropped
/// (a spike from a passing magnet) and the mean is taken again. Returns null
/// when there is no finite sample.
HeadingEstimate? estimateHeading(
  Iterable<double> samples, {
  double outlierDegrees = 30,
}) {
  final finite = [
    for (final sample in samples)
      if (sample.isFinite) sample,
  ];
  if (finite.isEmpty) {
    return null;
  }

  var kept = finite;
  final first = _circularMean(finite);
  if (finite.length >= 3) {
    final withoutOutliers = [
      for (final sample in finite)
        if (angularDifferenceDegrees(sample, first) <= outlierDegrees) sample,
    ];
    // Keep the spikes if dropping them would leave too little to go on.
    if (withoutOutliers.length >= 2) {
      kept = withoutOutliers;
    }
  }

  return HeadingEstimate(
    headingDegrees: _circularMean(kept),
    spreadDegrees: kept.length < 2 ? null : _circularSpreadDegrees(kept),
    sampleCount: kept.length,
  );
}

/// The smallest angle between two headings, 0 to 180 degrees.
double angularDifferenceDegrees(double a, double b) {
  final difference = (a - b).abs() % 360;
  return difference > 180 ? 360 - difference : difference;
}

double _circularMean(List<double> samples) {
  var sin = 0.0;
  var cos = 0.0;
  for (final sample in samples) {
    final radians = sample * math.pi / 180;
    sin += math.sin(radians);
    cos += math.cos(radians);
  }
  final degrees = math.atan2(sin, cos) * 180 / math.pi;
  final normalized = degrees % 360;
  // A tiny negative angle can round up to exactly 360.
  return normalized >= 360 ? 0 : normalized;
}

double _circularSpreadDegrees(List<double> samples) {
  var sin = 0.0;
  var cos = 0.0;
  for (final sample in samples) {
    final radians = sample * math.pi / 180;
    sin += math.sin(radians);
    cos += math.cos(radians);
  }
  final meanResultantLength =
      math.sqrt(sin * sin + cos * cos) / samples.length;
  if (meanResultantLength >= 1) {
    return 0;
  }
  // Circular standard deviation: sqrt(-2 ln R), which is about the ordinary
  // standard deviation when the samples are tightly grouped.
  final radians = math.sqrt(-2 * math.log(meanResultantLength));
  return radians * 180 / math.pi;
}

/// The mean of accelerometer [samples], or null for none. Hand tremor adds
/// noise to one reading; averaging a few steadies pitch and roll.
({double x, double y, double z})? meanAcceleration(
  Iterable<({double x, double y, double z})> samples,
) {
  var x = 0.0;
  var y = 0.0;
  var z = 0.0;
  var count = 0;
  for (final sample in samples) {
    if (!sample.x.isFinite || !sample.y.isFinite || !sample.z.isFinite) {
      continue;
    }
    x += sample.x;
    y += sample.y;
    z += sample.z;
    count++;
  }
  if (count == 0) {
    return null;
  }
  return (x: x / count, y: y / count, z: z / count);
}
