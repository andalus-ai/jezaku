/// Physical display orientation as reported by a host/platform adapter.
enum ARDisplayOrientation {
  unknown,
  portrait,
  portraitUpsideDown,
  landscape,
  landscapeLeft,
  landscapeRight,
}

/// Timestamped display-orientation metadata associated with a sensor sample.
///
/// This is deliberately separate from [ARSensorObservation.coordinateFrameId]:
/// display orientation does not change the sensor's native coordinate frame and
/// does not prove any sensor-to-display or sensor-to-camera axis mapping.
class ARDisplayOrientationObservation {
  const ARDisplayOrientationObservation({
    required this.orientation,
    required this.observedAt,
    required this.source,
    this.displayId,
    this.platformValue,
  });

  final ARDisplayOrientation orientation;
  final DateTime observedAt;

  /// Adapter identifier, e.g. a platform display-orientation API name.
  final String source;

  /// Optional platform-scoped display identity; never assumed portable.
  final String? displayId;

  /// Raw platform enum/value, retained for diagnostics without normalization.
  final String? platformValue;

  bool get hasKnownOrientation => orientation != ARDisplayOrientation.unknown;

  /// Returns true only when the observation is not future-dated and is within
  /// [maxAge] of [now]. A negative age limit is invalid.
  bool isFreshAt(DateTime now, {required Duration maxAge}) {
    if (maxAge.isNegative) return false;
    final age = now.toUtc().difference(observedAt.toUtc());
    return !age.isNegative && age <= maxAge;
  }

  Map<String, Object?> toMap() => <String, Object?>{
        'orientation': orientation.name,
        'observedAtEpochMillis': observedAt.toUtc().millisecondsSinceEpoch,
        'source': source,
        if (displayId != null) 'displayId': displayId,
        if (platformValue != null) 'platformValue': platformValue,
      };

  static ARDisplayOrientationObservation? fromMap(
    Map<dynamic, dynamic>? map,
  ) {
    if (map == null) return null;
    final rawOrientation = map['orientation'];
    final rawTimestamp = map['observedAtEpochMillis'];
    final rawSource = map['source'];
    if (rawOrientation is! String ||
        rawTimestamp is! num ||
        rawSource is! String ||
        rawSource.trim().isEmpty) {
      return null;
    }
    final orientation = ARDisplayOrientation.values.where(
      (value) => value.name == rawOrientation,
    );
    if (orientation.isEmpty) return null;
    final rawDisplayId = map['displayId'];
    final rawPlatformValue = map['platformValue'];
    return ARDisplayOrientationObservation(
      orientation: orientation.first,
      observedAt: DateTime.fromMillisecondsSinceEpoch(
        rawTimestamp.toInt(),
        isUtc: true,
      ),
      source: rawSource,
      displayId: rawDisplayId is String && rawDisplayId.trim().isNotEmpty
          ? rawDisplayId
          : null,
      platformValue: rawPlatformValue is String && rawPlatformValue.trim().isNotEmpty
          ? rawPlatformValue
          : null,
    );
  }
}
