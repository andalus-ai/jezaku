import 'ar_stationary_assessment.dart';
import 'models/ar_vector3.dart';

/// Lifecycle of a short-lived, evidence-backed gyroscope bias calibration.
enum ARGyroscopeCalibrationPhase {
  uncalibrated,
  calibrating,
  calibrated,
  degraded,
  expired,
}

enum ARGyroscopeCalibrationReason {
  awaitingStationaryWindow,
  collectingStableWindows,
  calibrated,
  insufficientEvidence,
  stationaryWindowRejected,
  windowTimeRegression,
  windowGapExceeded,
  biasInconsistent,
  calibrationExpired,
  calibrationDriftDetected,
  interrupted,
  reset,
}

/// In-memory calibration evidence. No persistence or automatic sensor correction.
class ARGyroscopeCalibrationSnapshot {
  const ARGyroscopeCalibrationSnapshot({
    required this.phase,
    required this.reason,
    required this.windowCount,
    this.candidateBiasRadiansPerSecond,
    this.calibratedBiasRadiansPerSecond,
    this.startedAt,
    this.lastWindowAt,
    this.calibratedAt,
    this.expiresAt,
  });

  final ARGyroscopeCalibrationPhase phase;
  final ARGyroscopeCalibrationReason reason;
  final int windowCount;
  final ARVector3? candidateBiasRadiansPerSecond;
  final ARVector3? calibratedBiasRadiansPerSecond;
  final DateTime? startedAt;
  final DateTime? lastWindowAt;
  final DateTime? calibratedAt;
  final DateTime? expiresAt;

  bool get isUsable =>
      phase == ARGyroscopeCalibrationPhase.calibrated &&
      calibratedBiasRadiansPerSecond != null &&
      expiresAt != null;
}

/// Accumulates independent stationary-window bias candidates conservatively.
///
/// Every accepted window must be later than the previous window and within the
/// configured gap. Calibration requires both a minimum window count and a
/// minimum elapsed span, plus bounded vector disagreement around the mean.
/// Any rejected/moving window or explicit interruption clears the evidence.
/// A calibrated bias is immutable until expiry, drift detection, interruption,
/// or reset. This class never modifies sensor samples.
class ARGyroscopeCalibrationLifecycle {
  ARGyroscopeCalibrationLifecycle({
    this.minimumWindows = 5,
    this.minimumCalibrationSpan = const Duration(seconds: 2),
    this.maximumWindowGap = const Duration(seconds: 1),
    this.maximumBiasDeviationRadiansPerSecond = 0.01,
    this.calibrationValidity = const Duration(minutes: 10),
    this.maximumCalibrationDriftRadiansPerSecond = 0.02,
    this.maximumAssessmentAge = const Duration(milliseconds: 500),
    this.maximumAssessmentAge = const Duration(milliseconds: 500),
  }) {
    if (minimumWindows < 2 ||
        minimumCalibrationSpan < Duration.zero ||
        maximumWindowGap <= Duration.zero ||
        !maximumBiasDeviationRadiansPerSecond.isFinite ||
        maximumBiasDeviationRadiansPerSecond < 0 ||
        calibrationValidity <= Duration.zero ||
        maximumAssessmentAge < Duration.zero ||
        maximumAssessmentAge < Duration.zero ||
        !maximumCalibrationDriftRadiansPerSecond.isFinite ||
        maximumCalibrationDriftRadiansPerSecond < 0) {
      throw ArgumentError('Invalid gyroscope calibration lifecycle limits.');
    }
  }

  final int minimumWindows;
  final Duration minimumCalibrationSpan;
  final Duration maximumWindowGap;
  final double maximumBiasDeviationRadiansPerSecond;
  final Duration calibrationValidity;
  final double maximumCalibrationDriftRadiansPerSecond;
  final Duration maximumAssessmentAge;
  final Duration maximumAssessmentAge;

  final List<ARVector3> _candidates = <ARVector3>[];
  ARGyroscopeCalibrationPhase _phase = ARGyroscopeCalibrationPhase.uncalibrated;
  ARGyroscopeCalibrationReason _reason =
      ARGyroscopeCalibrationReason.awaitingStationaryWindow;
  DateTime? _startedAt;
  DateTime? _lastWindowAt;
  DateTime? _calibratedAt;
  DateTime? _expiresAt;
  ARVector3? _calibratedBias;

  /// Current snapshot for diagnostics. Use [snapshotAt] before authorizing use.
  ARGyroscopeCalibrationSnapshot get snapshot => _buildSnapshot();

  /// Returns a time-checked snapshot, expiring calibration at its deadline.
  ARGyroscopeCalibrationSnapshot snapshotAt(DateTime now) {
    _expireIfNeeded(now.toUtc());
    return _buildSnapshot();
  }

  ARGyroscopeCalibrationSnapshot _buildSnapshot() => ARGyroscopeCalibrationSnapshot(
        phase: _phase,
        reason: _reason,
        windowCount: _candidates.length,
        candidateBiasRadiansPerSecond: _mean(_candidates),
        calibratedBiasRadiansPerSecond: _calibratedBias,
        startedAt: _startedAt,
        lastWindowAt: _lastWindowAt,
        calibratedAt: _calibratedAt,
        expiresAt: _expiresAt,
      );

  ARGyroscopeCalibrationSnapshot observe(
    ARStationaryAssessment assessment, {
    required DateTime now,
  }) {
    final instant = now.toUtc();
    _expireIfNeeded(instant);
    if (!assessment.isStationary ||
        assessment.gyroBiasRadiansPerSecond == null ||
        assessment.observedAt == null) {
      _clearEvidence(
        ARGyroscopeCalibrationPhase.degraded,
        ARGyroscopeCalibrationReason.stationaryWindowRejected,
      );
      return snapshot;
    }

    final observedAt = assessment.observedAt!.toUtc();
    if (observedAt.isAfter(instant)) {
      _clearEvidence(
        ARGyroscopeCalibrationPhase.degraded,
        ARGyroscopeCalibrationReason.windowTimeRegression,
      );
      return snapshot;
    }
    if (instant.difference(observedAt) > maximumAssessmentAge) {
      _clearEvidence(
        ARGyroscopeCalibrationPhase.degraded,
        ARGyroscopeCalibrationReason.stationaryWindowRejected,
      );
      return snapshot;
    }
    if (instant.difference(observedAt) > maximumAssessmentAge) {
      _clearEvidence(
        ARGyroscopeCalibrationPhase.degraded,
        ARGyroscopeCalibrationReason.stationaryWindowRejected,
      );
      return snapshot;
    }

    final candidate = assessment.gyroBiasRadiansPerSecond!;
    if (_phase == ARGyroscopeCalibrationPhase.calibrated) {
      if ((_calibratedBias! - candidate).length >
          maximumCalibrationDriftRadiansPerSecond) {
        _clearEvidence(
          ARGyroscopeCalibrationPhase.degraded,
          ARGyroscopeCalibrationReason.calibrationDriftDetected,
        );
      }
      return snapshot;
    }

    if (_lastWindowAt != null) {
      final gap = observedAt.difference(_lastWindowAt!);
      if (gap <= Duration.zero) {
        _clearEvidence(
          ARGyroscopeCalibrationPhase.degraded,
          ARGyroscopeCalibrationReason.windowTimeRegression,
        );
        return snapshot;
      }
      if (gap > maximumWindowGap) {
        _clearEvidence(
          ARGyroscopeCalibrationPhase.degraded,
          ARGyroscopeCalibrationReason.windowGapExceeded,
        );
        return snapshot;
      }
    } else {
      _startedAt = observedAt;
    }

    _candidates.add(candidate);
    _lastWindowAt = observedAt;
    final average = _mean(_candidates)!;
    final maximumDeviation = _candidates
        .map((value) => (value - average).length)
        .reduce((a, b) => a > b ? a : b);
    if (maximumDeviation > maximumBiasDeviationRadiansPerSecond) {
      _clearEvidence(
        ARGyroscopeCalibrationPhase.degraded,
        ARGyroscopeCalibrationReason.biasInconsistent,
      );
      return snapshot;
    }

    final span = observedAt.difference(_startedAt!);
    if (_candidates.length >= minimumWindows &&
        span >= minimumCalibrationSpan) {
      _calibratedBias = average;
      _calibratedAt = instant;
      _expiresAt = instant.add(calibrationValidity);
      _phase = ARGyroscopeCalibrationPhase.calibrated;
      _reason = ARGyroscopeCalibrationReason.calibrated;
    } else {
      _phase = ARGyroscopeCalibrationPhase.calibrating;
      _reason = ARGyroscopeCalibrationReason.collectingStableWindows;
    }
    return snapshot;
  }

  /// Call on pause, sensor stream loss, session replacement or clock reset.
  ARGyroscopeCalibrationSnapshot interrupt() {
    _clearEvidence(
      ARGyroscopeCalibrationPhase.degraded,
      ARGyroscopeCalibrationReason.interrupted,
    );
    return snapshot;
  }

  /// Explicitly discard calibration and all in-progress evidence.
  ARGyroscopeCalibrationSnapshot reset() {
    _clearEvidence(
      ARGyroscopeCalibrationPhase.uncalibrated,
      ARGyroscopeCalibrationReason.reset,
    );
    return snapshot;
  }

  void _expireIfNeeded(DateTime now) {
    if (_phase == ARGyroscopeCalibrationPhase.calibrated &&
        _expiresAt != null &&
        !now.isBefore(_expiresAt!)) {
      _clearEvidence(
        ARGyroscopeCalibrationPhase.expired,
        ARGyroscopeCalibrationReason.calibrationExpired,
      );
    }
  }

  void _clearEvidence(
    ARGyroscopeCalibrationPhase phase,
    ARGyroscopeCalibrationReason reason,
  ) {
    _candidates.clear();
    _phase = phase;
    _reason = reason;
    _startedAt = null;
    _lastWindowAt = null;
    _calibratedAt = null;
    _expiresAt = null;
    _calibratedBias = null;
  }

  static ARVector3? _mean(List<ARVector3> values) {
    if (values.isEmpty) return null;
    return ARVector3(
      values.map((value) => value.x).reduce((a, b) => a + b) / values.length,
      values.map((value) => value.y).reduce((a, b) => a + b) / values.length,
      values.map((value) => value.z).reduce((a, b) => a + b) / values.length,
    );
  }
}
