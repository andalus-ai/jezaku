part of '../anchor_memory.dart';

class AnchorCaptureMetadata {
  const AnchorCaptureMetadata({
    required this.altitudeMeters,
    required this.headingDegrees,
    required this.pitchDegrees,
    required this.rollDegrees,
    required this.gpsAccuracyMeters,
    required this.anchorType,
    required this.captureSource,
    this.altitudeAccuracyMeters,
    this.headingSpreadDegrees,
    this.correctionEastMeters = 0,
    this.correctionNorthMeters = 0,
    this.correctionUpMeters = 0,
    this.manualCorrectionSavedAt,
    this.localAnchorId,
    this.localAnchorPose,
    this.cloudAnchorId,
    this.cloudAnchorExpiresAt,
  });

  final double altitudeMeters;
  final double headingDegrees;
  final double pitchDegrees;
  final double rollDegrees;
  final double gpsAccuracyMeters;

  /// How far off the altitude may be, in metres (the vertical accuracy the
  /// device reported). Null when the device gave none or the frame was saved
  /// before this was recorded.
  final double? altitudeAccuracyMeters;

  /// How much the compass readings swung while sampling the heading, in
  /// degrees. Null when only one reading was taken or the frame is older.
  final double? headingSpreadDegrees;
  final String anchorType;
  final String captureSource;
  final double correctionEastMeters;
  final double correctionNorthMeters;
  final double correctionUpMeters;
  final DateTime? manualCorrectionSavedAt;
  final String? localAnchorId;
  final AnchorLocalPose? localAnchorPose;
  final String? cloudAnchorId;
  final DateTime? cloudAnchorExpiresAt;

  bool get hasManualCorrection {
    return correctionEastMeters != 0 ||
        correctionNorthMeters != 0 ||
        correctionUpMeters != 0;
  }

  String get manualCorrectionOffsetLabel {
    if (!hasManualCorrection) {
      return 'No manual correction';
    }
    return 'Correction E ${correctionEastMeters.toStringAsFixed(1)} m, '
        'N ${correctionNorthMeters.toStringAsFixed(1)} m, '
        'U ${correctionUpMeters.toStringAsFixed(1)} m';
  }

  String get manualCorrectionSavedLabel {
    final savedAt = manualCorrectionSavedAt;
    if (savedAt == null) {
      return 'Correction not saved';
    }
    return 'Correction saved ${_formatCaptureTime(savedAt)}';
  }

  bool get hasCloudAnchor {
    return localAnchorId != null && cloudAnchorId != null;
  }

  bool get hasLocalPose {
    return localAnchorPose != null;
  }

  String get localPoseStatusLabel {
    final pose = localAnchorPose;
    if (pose == null) {
      return 'Geo/orientation placement';
    }
    return pose.surfaceLabel;
  }

  bool isCloudAnchorExpired({DateTime? now}) {
    final expiresAt = cloudAnchorExpiresAt;
    if (!hasCloudAnchor || expiresAt == null) {
      return false;
    }
    return expiresAt
            .toUtc()
            .difference((now ?? DateTime.now()).toUtc())
            .inMicroseconds <=
        0;
  }

  String cloudAnchorStatusLabel({DateTime? now}) {
    if (!hasCloudAnchor) {
      return 'Local AR anchor';
    }
    final expiresAt = cloudAnchorExpiresAt;
    if (expiresAt == null) {
      return 'Cloud anchor persisted';
    }

    final remaining = expiresAt.toUtc().difference(
          (now ?? DateTime.now()).toUtc(),
        );
    if (remaining.inMicroseconds <= 0) {
      return 'Cloud anchor expired';
    }
    if (remaining.inDays == 0) {
      return 'Cloud anchor expires today';
    }
    if (remaining.inDays == 1) {
      return 'Cloud anchor expires tomorrow';
    }
    return 'Cloud anchor ${remaining.inDays} days left';
  }

  AnchorHealth get health {
    if (gpsAccuracyMeters <= 3) {
      return AnchorHealth.highPrecision;
    }
    if (gpsAccuracyMeters <= 8) {
      return AnchorHealth.goodPrecision;
    }
    return AnchorHealth.needsCalibration;
  }

  String get qualityLabel => health.englishLabel;

  String get accuracyLabel => '+/- ${gpsAccuracyMeters.toStringAsFixed(1)} m';

  String get headingLabel {
    if (!headingDegrees.isFinite) {
      return 'No heading';
    }
    return '${headingDegrees.toStringAsFixed(0)} deg $directionLabel';
  }

  String get directionLabel {
    if (!headingDegrees.isFinite) {
      return 'Unknown';
    }
    const directions = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'];
    final normalizedHeading = headingDegrees % 360;
    final index = ((normalizedHeading + 22.5) / 45).floor() % directions.length;
    return directions[index];
  }

  String get attitudeLabel {
    return '${pitchDegrees.toStringAsFixed(1)} deg / '
        '${rollDegrees.toStringAsFixed(1)} deg';
  }

  String get calibrationReasonLabel {
    final reasons = calibrationReasonLabels;
    if (reasons.isEmpty) {
      return 'Placement aligned';
    }
    return reasons.join(' - ');
  }

  String get calibrationIssueCountLabel {
    final count = calibrationIssueCount;
    return '$count placement issue${count == 1 ? '' : 's'}';
  }

  int get calibrationIssueCount => calibrationReasonLabels.length;

  int get calibrationPriorityScore {
    return (hasGpsDrift ? 3 : 0) +
        (hasCompassDrift ? 2 : 0) +
        (hasTiltDrift ? 1 : 0);
  }

  AnchorCalibrationSuggestion get suggestedCorrection {
    if (calibrationIssueCount > 1) {
      return const AnchorCalibrationSuggestion(
        title: 'Multi-sensor correction',
        description: 'Balances GPS drift, compass alignment, and tilt cleanup.',
        eastMeters: 2.0,
        northMeters: -0.8,
        upMeters: 0.6,
      );
    }
    if (hasGpsDrift) {
      return const AnchorCalibrationSuggestion(
        title: 'GPS drift correction',
        description: 'Nudges the anchor back toward the capture point.',
        eastMeters: 1.5,
        northMeters: -0.5,
        upMeters: 0.3,
      );
    }
    if (hasCompassDrift) {
      return const AnchorCalibrationSuggestion(
        title: 'Compass alignment correction',
        description: 'Offsets the anchor laterally while compass is reviewed.',
        eastMeters: 0.8,
        northMeters: 0.8,
        upMeters: 0,
      );
    }
    if (hasTiltDrift) {
      return const AnchorCalibrationSuggestion(
        title: 'Leveling correction',
        description: 'Raises the anchor slightly to compensate for high tilt.',
        eastMeters: 0,
        northMeters: 0.4,
        upMeters: 0.6,
      );
    }
    return const AnchorCalibrationSuggestion(
      title: 'Standard alignment correction',
      description: 'Applies a small manual nudge for visual alignment.',
      eastMeters: 1.5,
      northMeters: -0.5,
      upMeters: 0.3,
    );
  }

  List<String> get calibrationReasonLabels {
    return [
      if (hasGpsDrift) 'GPS drift high',
      if (hasCompassDrift) 'Compass unavailable',
      if (hasTiltDrift) 'High tilt',
    ];
  }

  String get calibrationGuidanceLabel {
    if (hasGpsDrift) {
      return 'Move near open sky for better GPS.';
    }
    if (hasCompassDrift) {
      return 'Rotate slowly until compass locks.';
    }
    if (hasTiltDrift) {
      return 'Level the phone before capture.';
    }
    return 'Anchor placement is ready.';
  }

  bool get needsCalibration {
    return hasGpsDrift || hasCompassDrift || hasTiltDrift;
  }

  bool get hasGpsDrift => gpsAccuracyMeters > 8;

  bool get hasCompassDrift => !headingDegrees.isFinite;

  bool get hasTiltDrift => _attitudeNeedsCalibration;

  bool get _attitudeNeedsCalibration {
    return pitchDegrees.abs() > 10 || rollDegrees.abs() > 6;
  }

  AnchorCaptureMetadata copyWith({
    double? altitudeMeters,
    double? headingDegrees,
    double? pitchDegrees,
    double? rollDegrees,
    double? gpsAccuracyMeters,
    double? altitudeAccuracyMeters,
    double? headingSpreadDegrees,
    String? anchorType,
    String? captureSource,
    double? correctionEastMeters,
    double? correctionNorthMeters,
    double? correctionUpMeters,
    Object? manualCorrectionSavedAt = _unchanged,
    String? localAnchorId,
    Object? localAnchorPose = _unchanged,
    String? cloudAnchorId,
    DateTime? cloudAnchorExpiresAt,
  }) {
    return AnchorCaptureMetadata(
      altitudeMeters: altitudeMeters ?? this.altitudeMeters,
      headingDegrees: headingDegrees ?? this.headingDegrees,
      pitchDegrees: pitchDegrees ?? this.pitchDegrees,
      rollDegrees: rollDegrees ?? this.rollDegrees,
      gpsAccuracyMeters: gpsAccuracyMeters ?? this.gpsAccuracyMeters,
      altitudeAccuracyMeters:
          altitudeAccuracyMeters ?? this.altitudeAccuracyMeters,
      headingSpreadDegrees: headingSpreadDegrees ?? this.headingSpreadDegrees,
      anchorType: anchorType ?? this.anchorType,
      captureSource: captureSource ?? this.captureSource,
      correctionEastMeters: correctionEastMeters ?? this.correctionEastMeters,
      correctionNorthMeters:
          correctionNorthMeters ?? this.correctionNorthMeters,
      correctionUpMeters: correctionUpMeters ?? this.correctionUpMeters,
      manualCorrectionSavedAt: identical(manualCorrectionSavedAt, _unchanged)
          ? this.manualCorrectionSavedAt
          : manualCorrectionSavedAt as DateTime?,
      localAnchorId: localAnchorId ?? this.localAnchorId,
      localAnchorPose: identical(localAnchorPose, _unchanged)
          ? this.localAnchorPose
          : localAnchorPose as AnchorLocalPose?,
      cloudAnchorId: cloudAnchorId ?? this.cloudAnchorId,
      cloudAnchorExpiresAt: cloudAnchorExpiresAt ?? this.cloudAnchorExpiresAt,
    );
  }
}
