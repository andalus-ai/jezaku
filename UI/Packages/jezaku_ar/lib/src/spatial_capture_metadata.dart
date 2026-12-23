/// Privacy-aware spatial evidence attached to a captured memory or snapshot.
///
/// Coordinates and altitude are optional and are omitted from serialized maps
/// by default. Accuracy/provenance can be retained without retaining a precise
/// location history. This model does not authorize visibility or placement.
enum JejakuCaptureCoordinateFrame { wgs84, arSession, localEnu, unknown }

enum JejakuCaptureHeadingReference {
  trueNorth,
  magneticNorth,
  deviceRelative,
  unknown,
}

enum JejakuCaptureAltitudeReference {
  ellipsoid,
  meanSeaLevel,
  relativeToOrigin,
  unknown,
}

class JejakuSpatialCaptureMetadata {
  JejakuSpatialCaptureMetadata({
    required DateTime observedAt,
    required this.source,
    this.coordinateFrame = JejakuCaptureCoordinateFrame.unknown,
    this.latitude,
    this.longitude,
    this.horizontalUncertaintyMeters,
    this.altitudeMeters,
    this.altitudeReference = JejakuCaptureAltitudeReference.unknown,
    this.verticalUncertaintyMeters,
    this.headingDegrees,
    this.headingReference = JejakuCaptureHeadingReference.unknown,
    this.headingUncertaintyDegrees,
    this.magneticDeclinationDegrees,
    this.declinationApplied = false,
    this.declinationModel,
    this.declinationObservedAt,
  }) : observedAt = observedAt.toUtc() {
    if (source.trim().isEmpty) {
      throw ArgumentError.value(source, 'source', 'Must not be blank.');
    }
    _validatePair(latitude, longitude);
    if ((latitude != null || longitude != null) &&
        coordinateFrame != JejakuCaptureCoordinateFrame.wgs84) {
      throw ArgumentError(
        'Latitude/longitude require the WGS84 coordinate frame.',
      );
    }
    _validateFinite(latitude, 'latitude');
    _validateFinite(longitude, 'longitude');
    if (latitude != null && (latitude! < -90 || latitude! > 90)) {
      throw ArgumentError.value(latitude, 'latitude', 'Must be in [-90, 90].');
    }
    if (longitude != null && (longitude! < -180 || longitude! > 180)) {
      throw ArgumentError.value(
        longitude,
        'longitude',
        'Must be in [-180, 180].',
      );
    }
    _validateNonNegative(horizontalUncertaintyMeters, 'horizontalUncertaintyMeters');
    _validateNonNegative(verticalUncertaintyMeters, 'verticalUncertaintyMeters');
    _validateNonNegative(headingUncertaintyDegrees, 'headingUncertaintyDegrees');
    _validateFinite(altitudeMeters, 'altitudeMeters');
    _validateFinite(headingDegrees, 'headingDegrees');
    _validateFinite(magneticDeclinationDegrees, 'magneticDeclinationDegrees');
    if (headingDegrees != null &&
        (headingDegrees! < 0 || headingDegrees! >= 360)) {
      throw ArgumentError.value(
        headingDegrees,
        'headingDegrees',
        'Must be normalized to [0, 360).',
      );
    }
    if (declinationApplied &&
        (headingReference != JejakuCaptureHeadingReference.trueNorth ||
            headingDegrees == null ||
            magneticDeclinationDegrees == null ||
            declinationModel == null ||
            declinationModel!.trim().isEmpty ||
            declinationObservedAt == null)) {
      throw ArgumentError(
        'Applied declination requires true-north output, a correction value, '
        'model provenance, and correction observation time.',
      );
    }
    if (declinationModel != null && declinationModel!.trim().isEmpty) {
      throw ArgumentError.value(
        declinationModel,
        'declinationModel',
        'Must not be blank when supplied.',
      );
    }
  }

  final DateTime observedAt;
  final String source;
  final JejakuCaptureCoordinateFrame coordinateFrame;
  final double? latitude;
  final double? longitude;
  final double? horizontalUncertaintyMeters;
  final double? altitudeMeters;
  final JejakuCaptureAltitudeReference altitudeReference;
  final double? verticalUncertaintyMeters;
  final double? headingDegrees;
  final JejakuCaptureHeadingReference headingReference;
  final double? headingUncertaintyDegrees;
  final double? magneticDeclinationDegrees;
  final bool declinationApplied;
  final String? declinationModel;
  final DateTime? declinationObservedAt;

  bool get hasPreciseLocation => latitude != null && longitude != null;

  /// Whether the metadata has enough evidence for a caller-defined precision
  /// decision. This is descriptive only; it does not grant placement rights.
  bool hasKnownHorizontalAccuracy() =>
      horizontalUncertaintyMeters != null &&
      horizontalUncertaintyMeters!.isFinite &&
      horizontalUncertaintyMeters! >= 0;

  /// Precise coordinates and altitude are excluded unless explicitly opted in.
  Map<String, Object?> toMap({bool includePreciseLocation = false}) =>
      <String, Object?>{
        'schemaVersion': 1,
        'observedAt': observedAt.toIso8601String(),
        'source': source,
        'coordinateFrame': coordinateFrame.name,
        if (includePreciseLocation) ...<String, Object?>{
          'latitude': latitude,
          'longitude': longitude,
          'altitudeMeters': altitudeMeters,
        },
        'horizontalUncertaintyMeters': horizontalUncertaintyMeters,
        'altitudeReference': altitudeReference.name,
        'verticalUncertaintyMeters': verticalUncertaintyMeters,
        'headingDegrees': headingDegrees,
        'headingReference': headingReference.name,
        'headingUncertaintyDegrees': headingUncertaintyDegrees,
        'magneticDeclinationDegrees': magneticDeclinationDegrees,
        'declinationApplied': declinationApplied,
        'declinationModel': declinationModel,
        'declinationObservedAt': declinationObservedAt?.toIso8601String(),
      };

  factory JejakuSpatialCaptureMetadata.fromMap(Map<dynamic, dynamic> map) {
    T enumValue<T extends Enum>(List<T> values, Object? raw, T fallback) {
      return values.firstWhere(
        (value) => value.name == raw,
        orElse: () => fallback,
      );
    }

    double? number(String key) {
      final value = map[key];
      if (value == null) return null;
      if (value is! num) throw FormatException('$key must be numeric.');
      return value.toDouble();
    }

    return JejakuSpatialCaptureMetadata(
      observedAt: DateTime.parse(map['observedAt'] as String),
      source: map['source'] as String,
      coordinateFrame: enumValue(
        JejakuCaptureCoordinateFrame.values,
        map['coordinateFrame'],
        JejakuCaptureCoordinateFrame.unknown,
      ),
      latitude: number('latitude'),
      longitude: number('longitude'),
      horizontalUncertaintyMeters: number('horizontalUncertaintyMeters'),
      altitudeMeters: number('altitudeMeters'),
      altitudeReference: enumValue(
        JejakuCaptureAltitudeReference.values,
        map['altitudeReference'],
        JejakuCaptureAltitudeReference.unknown,
      ),
      verticalUncertaintyMeters: number('verticalUncertaintyMeters'),
      headingDegrees: number('headingDegrees'),
      headingReference: enumValue(
        JejakuCaptureHeadingReference.values,
        map['headingReference'],
        JejakuCaptureHeadingReference.unknown,
      ),
      headingUncertaintyDegrees: number('headingUncertaintyDegrees'),
      magneticDeclinationDegrees: number('magneticDeclinationDegrees'),
      declinationApplied: map['declinationApplied'] == true,
      declinationModel: map['declinationModel'] as String?,
      declinationObservedAt: map['declinationObservedAt'] == null
          ? null
          : DateTime.parse(map['declinationObservedAt'] as String),
    );
  }

  static void _validatePair(double? latitude, double? longitude) {
    if ((latitude == null) != (longitude == null)) {
      throw ArgumentError('Latitude and longitude must be supplied together.');
    }
  }

  static void _validateFinite(double? value, String name) {
    if (value != null && !value.isFinite) {
      throw ArgumentError.value(value, name, 'Must be finite.');
    }
  }

  static void _validateNonNegative(double? value, String name) {
    _validateFinite(value, name);
    if (value != null && value < 0) {
      throw ArgumentError.value(value, name, 'Must be non-negative.');
    }
  }

  @override
  bool operator ==(Object other) =>
      other is JejakuSpatialCaptureMetadata &&
      observedAt == other.observedAt &&
      source == other.source &&
      coordinateFrame == other.coordinateFrame &&
      latitude == other.latitude &&
      longitude == other.longitude &&
      horizontalUncertaintyMeters == other.horizontalUncertaintyMeters &&
      altitudeMeters == other.altitudeMeters &&
      altitudeReference == other.altitudeReference &&
      verticalUncertaintyMeters == other.verticalUncertaintyMeters &&
      headingDegrees == other.headingDegrees &&
      headingReference == other.headingReference &&
      headingUncertaintyDegrees == other.headingUncertaintyDegrees &&
      magneticDeclinationDegrees == other.magneticDeclinationDegrees &&
      declinationApplied == other.declinationApplied &&
      declinationModel == other.declinationModel &&
      declinationObservedAt == other.declinationObservedAt;

  @override
  int get hashCode => Object.hash(
        observedAt,
        source,
        coordinateFrame,
        latitude,
        longitude,
        horizontalUncertaintyMeters,
        altitudeMeters,
        altitudeReference,
        verticalUncertaintyMeters,
        headingDegrees,
        headingReference,
        headingUncertaintyDegrees,
        magneticDeclinationDegrees,
        declinationApplied,
        declinationModel,
        declinationObservedAt,
      );
}
