import 'dart:math' as math;

enum ARCalibrationCaptureState { collecting, completed, aborted }
enum ARCalibrationFrameDisposition { accepted, rejected }

class ARCalibrationFrameEvidence {
  ARCalibrationFrameEvidence({
    required this.frameId, required this.capturedAt, required this.imageReference,
    required this.sha256, required this.imageWidth, required this.imageHeight,
    required this.expectedCornerCount, required this.detectedCornerCount,
    required this.targetCoverageFraction, required this.sharpnessScore,
    required this.saturatedPixelFraction,
  }) {
    if (frameId.trim().isEmpty || imageReference.trim().isEmpty ||
        !RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(sha256) ||
        imageWidth <= 0 || imageHeight <= 0 || expectedCornerCount <= 0 ||
        detectedCornerCount < 0 || detectedCornerCount > expectedCornerCount ||
        !targetCoverageFraction.isFinite || targetCoverageFraction < 0 ||
        targetCoverageFraction > 1 || !sharpnessScore.isFinite ||
        sharpnessScore < 0 || !saturatedPixelFraction.isFinite ||
        saturatedPixelFraction < 0 || saturatedPixelFraction > 1) {
      throw ArgumentError('Calibration frame evidence is malformed.');
    }
  }
  final String frameId;
  final DateTime capturedAt;
  final String imageReference;
  /// Caller-computed SHA-256; image bytes remain in external evidence storage.
  final String sha256;
  final int imageWidth;
  final int imageHeight;
  final int expectedCornerCount;
  final int detectedCornerCount;
  final double targetCoverageFraction;
  /// Caller-defined metric; policy thresholds must use the same metric/version.
  final double sharpnessScore;
  final double saturatedPixelFraction;
  double get cornerCompleteness => detectedCornerCount / expectedCornerCount;
}

class ARCalibrationCaptureSession {
  ARCalibrationCaptureSession({
    required this.sessionId, required this.platformId, required this.deviceModelId,
    required this.cameraId, required this.cameraFrameId, required this.lensId,
    required this.imageGeometry, required this.startedAt,
    required this.capturePipelineVersion,
    required List<ARCalibrationFrameEvidence> frames,
    required this.state, this.completedAt,
  }) : frames = List.unmodifiable(frames) {
    if ([sessionId, platformId, deviceModelId, cameraId, cameraFrameId,
            lensId, capturePipelineVersion].any((v) => v.trim().isEmpty) ||
        (state == ARCalibrationCaptureState.collecting && completedAt != null) ||
        (state != ARCalibrationCaptureState.collecting &&
            (completedAt == null || completedAt!.isBefore(startedAt)))) {
      throw ArgumentError('Calibration capture session identity or lifecycle is invalid.');
    }
    final ids = <String>{};
    for (final frame in this.frames) {
      if (!ids.add(frame.frameId) || frame.capturedAt.isBefore(startedAt) ||
          (completedAt != null && frame.capturedAt.isAfter(completedAt!)) ||
          frame.imageWidth != imageGeometry.outputWidth ||
          frame.imageHeight != imageGeometry.outputHeight) {
        throw ArgumentError('Calibration frames must be unique and match session time/image geometry.');
      }
    }
  }
  final String sessionId;
  final String platformId;
  final String deviceModelId;
  final String cameraId;
  final String cameraFrameId;
  final String lensId;
  final ARCameraImageGeometry imageGeometry;
  final DateTime startedAt;
  final DateTime? completedAt;
  final String capturePipelineVersion;
  final List<ARCalibrationFrameEvidence> frames;
  final ARCalibrationCaptureState state;
}

class ARCalibrationCapturePolicy {
  const ARCalibrationCapturePolicy({
    this.minimumCornerCompleteness = 1,
    this.minimumTargetCoverageFraction = 0.01,
    this.minimumSharpnessScore = 0,
    this.maximumSaturatedPixelFraction = 0.02,
  });
  final double minimumCornerCompleteness;
  final double minimumTargetCoverageFraction;
  final double minimumSharpnessScore;
  final double maximumSaturatedPixelFraction;
  bool get isValid =>
      minimumCornerCompleteness.isFinite && minimumCornerCompleteness > 0 &&
      minimumCornerCompleteness <= 1 &&
      minimumTargetCoverageFraction.isFinite &&
      minimumTargetCoverageFraction >= 0 && minimumTargetCoverageFraction <= 1 &&
      minimumSharpnessScore.isFinite && minimumSharpnessScore >= 0 &&
      maximumSaturatedPixelFraction.isFinite &&
      maximumSaturatedPixelFraction >= 0 && maximumSaturatedPixelFraction <= 1;
  ARCalibrationFrameDisposition assess(ARCalibrationFrameEvidence frame) {
    if (!isValid) throw ArgumentError('Calibration capture policy is invalid.');
    return frame.cornerCompleteness >= minimumCornerCompleteness &&
            frame.targetCoverageFraction >= minimumTargetCoverageFraction &&
            frame.sharpnessScore >= minimumSharpnessScore &&
            frame.saturatedPixelFraction <= maximumSaturatedPixelFraction
        ? ARCalibrationFrameDisposition.accepted
        : ARCalibrationFrameDisposition.rejected;
  }
}

class ARCalibrationFrameResidual {
  const ARCalibrationFrameResidual({
    required this.frameId, required this.sampleCount,
    required this.rmsErrorPixels, required this.maximumErrorPixels,
  });
  final String frameId;
  final int sampleCount;
  final double rmsErrorPixels;
  final double maximumErrorPixels;
  bool get isValid => frameId.trim().isNotEmpty && sampleCount > 0 &&
      rmsErrorPixels.isFinite && maximumErrorPixels.isFinite &&
      rmsErrorPixels >= 0 && maximumErrorPixels >= rmsErrorPixels;
}

class ARCalibrationValidationPolicy {
  const ARCalibrationValidationPolicy({
    this.minimumAcceptedFrames = 12,
    this.maximumRmsReprojectionErrorPixels = 0.8,
    this.maximumPerPointReprojectionErrorPixels = 2,
    this.maximumCalibrationAge = const Duration(days: 180),
  });
  final int minimumAcceptedFrames;
  final double maximumRmsReprojectionErrorPixels;
  final double maximumPerPointReprojectionErrorPixels;
  final Duration maximumCalibrationAge;
  bool get isValid => minimumAcceptedFrames > 0 &&
      maximumRmsReprojectionErrorPixels.isFinite &&
      maximumRmsReprojectionErrorPixels >= 0 &&
      maximumPerPointReprojectionErrorPixels.isFinite &&
      maximumPerPointReprojectionErrorPixels >= 0 &&
      !maximumCalibrationAge.isNegative;
}

/// Accepted means mathematically validated, not approved for publication.
class ARCalibrationValidationReport {
  ARCalibrationValidationReport._({
    required this.isAccepted, required this.reason,
    required this.acceptedFrameCount, required this.rejectedFrameCount,
    required this.rmsReprojectionErrorPixels,
    required this.maximumReprojectionErrorPixels,
    required this.evaluatedAt, required this.sessionId,
    required this.profileEvidenceDigest,
  });
  final bool isAccepted;
  final String reason;
  final int acceptedFrameCount;
  final int rejectedFrameCount;
  final double? rmsReprojectionErrorPixels;
  final double? maximumReprojectionErrorPixels;
  final DateTime evaluatedAt;
  final String sessionId;
  final String profileEvidenceDigest;

  static ARCalibrationValidationReport evaluate({
    required ARCalibrationCaptureSession session,
    required ARCalibrationCapturePolicy capturePolicy,
    required ARCalibrationValidationPolicy validationPolicy,
    required List<ARCalibrationFrameResidual> residuals,
    required String profileEvidenceDigest,
    required DateTime calibratedAt,
    required DateTime evaluatedAt,
  }) {
    ARCalibrationValidationReport result({
      required bool accepted, required String reason,
      required int acceptedCount, required int rejectedCount,
      double? rms, double? maximum,
    }) => ARCalibrationValidationReport._(
      isAccepted: accepted, reason: reason,
      acceptedFrameCount: acceptedCount, rejectedFrameCount: rejectedCount,
      rmsReprojectionErrorPixels: rms, maximumReprojectionErrorPixels: maximum,
      evaluatedAt: evaluatedAt, sessionId: session.sessionId,
      profileEvidenceDigest: profileEvidenceDigest,
    );
    if (!RegExp(r'^[a-fA-F0-9]{64}
      return result(accepted: false, reason: 'invalidPolicy',
          acceptedCount: 0, rejectedCount: session.frames.length);
    }
    if (session.state != ARCalibrationCaptureState.completed ||
        session.completedAt == null) {
      return result(accepted: false, reason: 'sessionNotCompleted',
          acceptedCount: 0, rejectedCount: session.frames.length);
    }
    if (calibratedAt.isBefore(session.startedAt) ||
        calibratedAt.isAfter(session.completedAt!) ||
        evaluatedAt.isBefore(calibratedAt) ||
        evaluatedAt.difference(calibratedAt) > validationPolicy.maximumCalibrationAge) {
      return result(accepted: false, reason: 'calibrationTimeInvalid',
          acceptedCount: 0, rejectedCount: session.frames.length);
    }
    final acceptedFrames = session.frames.where((f) =>
      capturePolicy.assess(f) == ARCalibrationFrameDisposition.accepted).toList();
    final rejectedCount = session.frames.length - acceptedFrames.length;
    if (acceptedFrames.length < validationPolicy.minimumAcceptedFrames) {
      return result(accepted: false, reason: 'insufficientAcceptedFrames',
          acceptedCount: acceptedFrames.length, rejectedCount: rejectedCount);
    }
    final byId = <String, ARCalibrationFrameResidual>{};
    for (final residual in residuals) {
      if (!residual.isValid || byId.containsKey(residual.frameId)) {
        return result(accepted: false, reason: 'invalidResidualEvidence',
            acceptedCount: acceptedFrames.length, rejectedCount: rejectedCount);
      }
      byId[residual.frameId] = residual;
    }
    final acceptedIds = acceptedFrames.map((f) => f.frameId).toSet();
    if (byId.length != acceptedIds.length || !byId.keys.toSet().containsAll(acceptedIds)) {
      return result(accepted: false, reason: 'residualEvidenceIncomplete',
          acceptedCount: acceptedFrames.length, rejectedCount: rejectedCount);
    }
    var weightedSquaredError = 0.0;
    var totalSamples = 0;
    var maximum = 0.0;
    for (final residual in byId.values) {
      weightedSquaredError += residual.sampleCount *
          residual.rmsErrorPixels * residual.rmsErrorPixels;
      totalSamples += residual.sampleCount;
      if (residual.maximumErrorPixels > maximum) maximum = residual.maximumErrorPixels;
    }
    final rms = math.sqrt(weightedSquaredError / totalSamples);
    if (rms > validationPolicy.maximumRmsReprojectionErrorPixels ||
        maximum > validationPolicy.maximumPerPointReprojectionErrorPixels) {
      return result(accepted: false, reason: 'reprojectionErrorExceeded',
          acceptedCount: acceptedFrames.length, rejectedCount: rejectedCount,
          rms: rms, maximum: maximum);
    }
    return result(accepted: true, reason: 'validatedPendingHumanReview',
        acceptedCount: acceptedFrames.length, rejectedCount: rejectedCount,
        rms: rms, maximum: maximum);
  }
}

enum ARCalibrationReviewDecision { pending, approved, rejected }

class ARCalibrationProfileReview {
  ARCalibrationProfileReview({
    required this.profileEvidenceDigest, required this.validationSessionId,
    required this.decision, this.reviewerId, this.reviewedAt, this.notes,
  }) {
    if (!RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(profileEvidenceDigest) ||
        validationSessionId.trim().isEmpty ||
        (reviewerId != null && reviewerId!.trim().isEmpty) ||
        (notes != null && notes!.trim().isEmpty) ||
        (decision == ARCalibrationReviewDecision.pending &&
            (reviewerId != null || reviewedAt != null)) ||
        (decision != ARCalibrationReviewDecision.pending &&
            (reviewerId == null || reviewedAt == null))) {
      throw ArgumentError('Calibration review decision/evidence is invalid.');
    }
  }
  final String profileEvidenceDigest;
  final String validationSessionId;
  final ARCalibrationReviewDecision decision;
  final String? reviewerId;
  final DateTime? reviewedAt;
  final String? notes;
  bool canPublish(ARCalibrationValidationReport report) =>
      decision == ARCalibrationReviewDecision.approved &&
      reviewerId != null && reviewedAt != null && report.isAccepted &&
      report.sessionId == validationSessionId &&
      report.profileEvidenceDigest == profileEvidenceDigest &&
      !reviewedAt!.isBefore(report.evaluatedAt);
}
).hasMatch(profileEvidenceDigest)) {
      return result(accepted: false, reason: 'invalidProfileEvidenceDigest',
          acceptedCount: 0, rejectedCount: session.frames.length);
    }
    if (!capturePolicy.isValid || !validationPolicy.isValid) {
      return result(accepted: false, reason: 'invalidPolicy',
          acceptedCount: 0, rejectedCount: session.frames.length);
    }
    if (session.state != ARCalibrationCaptureState.completed ||
        session.completedAt == null) {
      return result(accepted: false, reason: 'sessionNotCompleted',
          acceptedCount: 0, rejectedCount: session.frames.length);
    }
    if (calibratedAt.isBefore(session.startedAt) ||
        calibratedAt.isAfter(session.completedAt!) ||
        evaluatedAt.isBefore(calibratedAt) ||
        evaluatedAt.difference(calibratedAt) > validationPolicy.maximumCalibrationAge) {
      return result(accepted: false, reason: 'calibrationTimeInvalid',
          acceptedCount: 0, rejectedCount: session.frames.length);
    }
    final acceptedFrames = session.frames.where((f) =>
      capturePolicy.assess(f) == ARCalibrationFrameDisposition.accepted).toList();
    final rejectedCount = session.frames.length - acceptedFrames.length;
    if (acceptedFrames.length < validationPolicy.minimumAcceptedFrames) {
      return result(accepted: false, reason: 'insufficientAcceptedFrames',
          acceptedCount: acceptedFrames.length, rejectedCount: rejectedCount);
    }
    final byId = <String, ARCalibrationFrameResidual>{};
    for (final residual in residuals) {
      if (!residual.isValid || byId.containsKey(residual.frameId)) {
        return result(accepted: false, reason: 'invalidResidualEvidence',
            acceptedCount: acceptedFrames.length, rejectedCount: rejectedCount);
      }
      byId[residual.frameId] = residual;
    }
    final acceptedIds = acceptedFrames.map((f) => f.frameId).toSet();
    if (byId.length != acceptedIds.length || !byId.keys.toSet().containsAll(acceptedIds)) {
      return result(accepted: false, reason: 'residualEvidenceIncomplete',
          acceptedCount: acceptedFrames.length, rejectedCount: rejectedCount);
    }
    var weightedSquaredError = 0.0;
    var totalSamples = 0;
    var maximum = 0.0;
    for (final residual in byId.values) {
      weightedSquaredError += residual.sampleCount *
          residual.rmsErrorPixels * residual.rmsErrorPixels;
      totalSamples += residual.sampleCount;
      if (residual.maximumErrorPixels > maximum) maximum = residual.maximumErrorPixels;
    }
    final rms = math.sqrt(weightedSquaredError / totalSamples);
    if (rms > validationPolicy.maximumRmsReprojectionErrorPixels ||
        maximum > validationPolicy.maximumPerPointReprojectionErrorPixels) {
      return result(accepted: false, reason: 'reprojectionErrorExceeded',
          acceptedCount: acceptedFrames.length, rejectedCount: rejectedCount,
          rms: rms, maximum: maximum);
    }
    return result(accepted: true, reason: 'validatedPendingHumanReview',
        acceptedCount: acceptedFrames.length, rejectedCount: rejectedCount,
        rms: rms, maximum: maximum);
  }
}

enum ARCalibrationReviewDecision { pending, approved, rejected }

class ARCalibrationProfileReview {
  ARCalibrationProfileReview({
    required this.profileEvidenceDigest, required this.validationSessionId,
    required this.decision, this.reviewerId, this.reviewedAt, this.notes,
  }) {
    if (!RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(profileEvidenceDigest) ||
        validationSessionId.trim().isEmpty ||
        (reviewerId != null && reviewerId!.trim().isEmpty) ||
        (notes != null && notes!.trim().isEmpty) ||
        (decision == ARCalibrationReviewDecision.pending &&
            (reviewerId != null || reviewedAt != null)) ||
        (decision != ARCalibrationReviewDecision.pending &&
            (reviewerId == null || reviewedAt == null))) {
      throw ArgumentError('Calibration review decision/evidence is invalid.');
    }
  }
  final String profileEvidenceDigest;
  final String validationSessionId;
  final ARCalibrationReviewDecision decision;
  final String? reviewerId;
  final DateTime? reviewedAt;
  final String? notes;
  bool canPublish(ARCalibrationValidationReport report) =>
      decision == ARCalibrationReviewDecision.approved &&
      reviewerId != null && reviewedAt != null && report.isAccepted &&
      report.sessionId == validationSessionId &&
      !reviewedAt!.isBefore(report.evaluatedAt);
}
