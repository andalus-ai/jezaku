/// Evidence-backed spatial quality metadata for a pose or anchor.
///
/// This deliberately stores uncertainty and provenance rather than an
/// uncalibrated percentage. Units are metres for position and degrees for
/// heading. Null uncertainty means "unknown", never zero error.
enum ARSpatialQuality { unavailable, low, limited, good }

class ARSpatialConfidence {
  const ARSpatialConfidence({
    required this.quality,
    required this.observedAt,
    required this.source,
    this.horizontalUncertaintyMeters,
    this.verticalUncertaintyMeters,
    this.headingUncertaintyDegrees,
    this.isTracking = false,
  });

  final ARSpatialQuality quality;
  final DateTime observedAt;
  final String source;
  final double? horizontalUncertaintyMeters;
  final double? verticalUncertaintyMeters;
  final double? headingUncertaintyDegrees;
  final bool isTracking;

  /// Whether the observation is still within the caller's freshness window.
  bool isFreshAt(DateTime now, Duration maxAge) {
    if (maxAge < Duration.zero) {
      throw ArgumentError.value(maxAge, 'maxAge', 'Must not be negative.');
    }
    final age = now.toUtc().difference(observedAt.toUtc());
    return !age.isNegative && age <= maxAge;
  }

  /// Conservative gate for placement operations that need bounded error.
  ///
  /// Thresholds are supplied by the use case; the engine does not invent a
  /// universal accuracy threshold. Missing uncertainty fails closed.
  bool supportsPrecisionSensitivePlacement({
    required DateTime now,
    required Duration maxAge,
    required double maxHorizontalUncertaintyMeters,
    required double maxVerticalUncertaintyMeters,
    required double maxHeadingUncertaintyDegrees,
  }) {
    _validateLimit(maxHorizontalUncertaintyMeters, 'maxHorizontalUncertaintyMeters');
    _validateLimit(maxVerticalUncertaintyMeters, 'maxVerticalUncertaintyMeters');
    _validateLimit(maxHeadingUncertaintyDegrees, 'maxHeadingUncertaintyDegrees');
    return quality == ARSpatialQuality.good &&
        isTracking &&
        isFreshAt(now, maxAge) &&
        _within(horizontalUncertaintyMeters, maxHorizontalUncertaintyMeters) &&
        _within(verticalUncertaintyMeters, maxVerticalUncertaintyMeters) &&
        _within(headingUncertaintyDegrees, maxHeadingUncertaintyDegrees);
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
        'quality': quality.name,
        'observedAt': observedAt.toUtc().toIso8601String(),
        'source': source,
        'horizontalUncertaintyMeters': horizontalUncertaintyMeters,
        'verticalUncertaintyMeters': verticalUncertaintyMeters,
        'headingUncertaintyDegrees': headingUncertaintyDegrees,
        'isTracking': isTracking,
      };

  factory ARSpatialConfidence.fromMap(Map<dynamic, dynamic> map) {
    final qualityName = map['quality'] as String?;
    final quality = ARSpatialQuality.values.firstWhere(
      (value) => value.name == qualityName,
      orElse: () => ARSpatialQuality.unavailable,
    );
    final source = map['source'] as String?;
    if (source == null || source.trim().isEmpty) {
      throw const FormatException('Spatial confidence source is required.');
    }
    return ARSpatialConfidence(
      quality: quality,
      observedAt: DateTime.parse(map['observedAt'] as String).toUtc(),
      source: source,
      horizontalUncertaintyMeters:
          _readUncertainty(map, 'horizontalUncertaintyMeters'),
      verticalUncertaintyMeters:
          _readUncertainty(map, 'verticalUncertaintyMeters'),
      headingUncertaintyDegrees:
          _readUncertainty(map, 'headingUncertaintyDegrees'),
      isTracking: map['isTracking'] as bool? ?? false,
    );
  }

  static double? _readUncertainty(Map<dynamic, dynamic> map, String key) {
    final value = map[key] as num?;
    if (value == null) return null;
    final result = value.toDouble();
    if (!result.isFinite || result < 0) {
      throw FormatException('$key must be a finite, non-negative number.');
    }
    return result;
  }

  static bool _within(double? value, double limit) =>
      value != null && value.isFinite && value >= 0 && value <= limit;

  static void _validateLimit(double value, String name) {
    if (!value.isFinite || value < 0) {
      throw ArgumentError.value(value, name, 'Must be finite and non-negative.');
    }
  }
}
