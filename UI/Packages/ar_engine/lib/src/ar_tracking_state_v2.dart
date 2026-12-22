import 'ar_camera.dart';
import 'ar_plane.dart';

/// Provider-neutral lifecycle state for a spatial tracking session.
///
/// This is deliberately separate from [ARTrackingState], which remains the
/// compact state emitted by existing camera and plane models.
enum ARTrackingPhase {
  starting,
  tracking,
  limited,
  lost,
  relocalizing,
  paused,
  stopped,
  unavailable,
  error,
}

/// Normalized reason for the current tracking condition.
enum ARTrackingReason {
  none,
  initializing,
  relocalizing,
  insufficientLight,
  insufficientFeatures,
  excessiveMotion,
  cameraUnavailable,
  permissionDenied,
  unsupportedDevice,
  sessionInterrupted,
  providerFailure,
  staleFrame,
  unknown,
}

/// A provider-neutral, timestamped view of tracking.
///
/// Unknown provider-specific reason codes are retained in [providerReasonCode]
/// rather than discarded. Timestamps are normalized to UTC.
class ARTrackingSnapshot {
  ARTrackingSnapshot({
    required this.phase,
    required this.reason,
    required DateTime observedAt,
    DateTime? lastFrameAt,
    this.provider,
    this.providerReasonCode,
    this.detail,
  })  : observedAt = observedAt.toUtc(),
        lastFrameAt = lastFrameAt?.toUtc() {
    if (provider != null && provider!.trim().isEmpty) {
      throw ArgumentError.value(provider, 'provider', 'Must not be blank.');
    }
    if (providerReasonCode != null && providerReasonCode!.trim().isEmpty) {
      throw ArgumentError.value(
        providerReasonCode,
        'providerReasonCode',
        'Must not be blank when supplied.',
      );
    }
    if (detail != null && detail!.trim().isEmpty) {
      throw ArgumentError.value(detail, 'detail', 'Must not be blank.');
    }
  }

  final ARTrackingPhase phase;
  final ARTrackingReason reason;
  final DateTime observedAt;
  final DateTime? lastFrameAt;
  final String? provider;
  final String? providerReasonCode;
  final String? detail;

  bool get isTracking => phase == ARTrackingPhase.tracking;

  bool get isOperational =>
      phase == ARTrackingPhase.tracking || phase == ARTrackingPhase.limited;

  /// A future-dated frame is treated as invalid, not as fresh.
  bool hasFreshFrame(DateTime now, Duration maxAge) {
    final frameAt = lastFrameAt;
    if (frameAt == null || maxAge < Duration.zero) return false;
    final age = now.toUtc().difference(frameAt);
    return !age.isNegative && age <= maxAge;
  }

  /// Conservative gate for creating new placement interactions.
  bool canStartPlacement({
    required DateTime now,
    Duration maxFrameAge = const Duration(seconds: 2),
  }) =>
      isTracking && hasFreshFrame(now, maxFrameAge);

  Map<String, dynamic> toMap() => {
        'schemaVersion': 1,
        'phase': phase.name,
        'reason': reason.name,
        'observedAt': observedAt.toIso8601String(),
        'lastFrameAt': lastFrameAt?.toIso8601String(),
        'provider': provider,
        'providerReasonCode': providerReasonCode,
        'detail': detail,
      };

  factory ARTrackingSnapshot.fromMap(Map<dynamic, dynamic> map) {
    return ARTrackingSnapshot(
      phase: _enumByName(ARTrackingPhase.values, map['phase']) ??
          ARTrackingPhase.unavailable,
      reason: _enumByName(ARTrackingReason.values, map['reason']) ??
          ARTrackingReason.unknown,
      observedAt: DateTime.parse(map['observedAt'] as String),
      lastFrameAt: map['lastFrameAt'] == null
          ? null
          : DateTime.parse(map['lastFrameAt'] as String),
      provider: map['provider'] as String?,
      providerReasonCode: map['providerReasonCode'] as String?,
      detail: map['detail'] as String?,
    );
  }

  /// Normalize the existing camera/plane tracking contract without changing
  /// its wire format. Provider-specific codes can be supplied separately.
  factory ARTrackingSnapshot.fromLegacy({
    required ARTrackingState state,
    ARTrackingFailureReason? failureReason,
    required DateTime observedAt,
    DateTime? lastFrameAt,
    String? provider,
    String? providerReasonCode,
  }) {
    final phase = switch (state) {
      ARTrackingState.initializing => ARTrackingPhase.starting,
      ARTrackingState.tracking => ARTrackingPhase.tracking,
      ARTrackingState.paused => ARTrackingPhase.paused,
      ARTrackingState.stopped => ARTrackingPhase.stopped,
    };
    final reason = switch (failureReason) {
      null || ARTrackingFailureReason.none => ARTrackingReason.none,
      ARTrackingFailureReason.initializing => ARTrackingReason.initializing,
      ARTrackingFailureReason.relocalizing => ARTrackingReason.relocalizing,
      ARTrackingFailureReason.insufficientLight =>
        ARTrackingReason.insufficientLight,
      ARTrackingFailureReason.insufficientFeatures =>
        ARTrackingReason.insufficientFeatures,
      ARTrackingFailureReason.excessiveMotion =>
        ARTrackingReason.excessiveMotion,
    };
    final normalizedPhase = reason == ARTrackingReason.relocalizing
        ? ARTrackingPhase.relocalizing
        : (state == ARTrackingState.initializing &&
                reason != ARTrackingReason.initializing
            ? ARTrackingPhase.limited
            : phase);
    return ARTrackingSnapshot(
      phase: normalizedPhase,
      reason: reason,
      observedAt: observedAt,
      lastFrameAt: lastFrameAt,
      provider: provider,
      providerReasonCode: providerReasonCode,
    );
  }
}

/// Result of comparing two tracking snapshots.
///
/// Returning to tracking after a degraded state requires explicit
/// revalidation. This class never revives anchors or interaction state.
class ARTrackingTransition {
  const ARTrackingTransition({
    required this.previous,
    required this.current,
    required this.requiresSpatialRevalidation,
  });

  factory ARTrackingTransition.between(
    ARTrackingSnapshot? previous,
    ARTrackingSnapshot current,
  ) {
    final wasDegraded = previous == null || !previous.isTracking;
    final recovered = current.isTracking;
    return ARTrackingTransition(
      previous: previous,
      current: current,
      requiresSpatialRevalidation: wasDegraded && recovered,
    );
  }

  final ARTrackingSnapshot? previous;
  final ARTrackingSnapshot current;
  final bool requiresSpatialRevalidation;

  bool get enteredTracking =>
      previous?.isTracking != true && current.isTracking;

  bool get lostTracking =>
      previous?.isTracking == true && !current.isTracking;
}

/// Explicit recovery decision; no automatic anchor or interaction restoration.
class ARTrackingRecovery {
  const ARTrackingRecovery({
    required this.snapshot,
    required this.requiresAnchorRevalidation,
    required this.requiresHitTestRefresh,
    required this.requiresUserConfirmation,
  });

  factory ARTrackingRecovery.fromTransition(
    ARTrackingTransition transition, {
    bool requireUserConfirmation = false,
  }) {
    final revalidate = transition.requiresSpatialRevalidation;
    return ARTrackingRecovery(
      snapshot: transition.current,
      requiresAnchorRevalidation: revalidate,
      requiresHitTestRefresh: revalidate,
      requiresUserConfirmation: revalidate && requireUserConfirmation,
    );
  }

  final ARTrackingSnapshot snapshot;
  final bool requiresAnchorRevalidation;
  final bool requiresHitTestRefresh;
  final bool requiresUserConfirmation;

  /// Recovery is only complete after the host explicitly confirms each
  /// required revalidation step.
  bool isComplete({
    required bool anchorsRevalidated,
    required bool hitTestsRefreshed,
    bool userConfirmed = false,
  }) =>
      (!requiresAnchorRevalidation || anchorsRevalidated) &&
      (!requiresHitTestRefresh || hitTestsRefreshed) &&
      (!requiresUserConfirmation || userConfirmed);
}

/// Tri-state feature probe for adapters that can distinguish unknown from
/// unsupported. Existing [ARCapabilities] booleans remain unchanged.
enum ARFeatureAvailability { supported, unsupported, unknown }

ARFeatureAvailability arFeatureAvailabilityFromValue(Object? value) {
  if (value == true) return ARFeatureAvailability.supported;
  if (value == false) return ARFeatureAvailability.unsupported;
  return ARFeatureAvailability.unknown;
}

T? _enumByName<T extends Enum>(List<T> values, Object? name) {
  if (name is! String) return null;
  for (final value in values) {
    if (value.name == name) return value;
  }
  return null;
}
