part of '../ar_diagnostics_timeline.dart';

ARDiagnosticsTimelineEventType? _eventTypeFromName(String? name) {
  if (name == null) {
    return null;
  }
  for (final type in ARDiagnosticsTimelineEventType.values) {
    if (type.name == name) {
      return type;
    }
  }
  return null;
}

ARDiagnosticsTimelineFacetKind? _facetKindFromName(String? name) {
  if (name == null) {
    return null;
  }
  for (final kind in ARDiagnosticsTimelineFacetKind.values) {
    if (kind.name == name) {
      return kind;
    }
  }
  return null;
}

String _facetKindLabel(ARDiagnosticsTimelineFacetKind kind) => switch (kind) {
      ARDiagnosticsTimelineFacetKind.type => 'Type',
      ARDiagnosticsTimelineFacetKind.severity => 'Severity',
      ARDiagnosticsTimelineFacetKind.source => 'Source',
      ARDiagnosticsTimelineFacetKind.session => 'Session',
    };

String _eventTypeLabel(ARDiagnosticsTimelineEventType type) => switch (type) {
      ARDiagnosticsTimelineEventType.sessionHealth => 'Session health',
      ARDiagnosticsTimelineEventType.captureDiagnostics =>
        'Capture diagnostics',
      ARDiagnosticsTimelineEventType.sessionLifecycle => 'Session lifecycle',
    };

ARSessionLifecycleEventKind? _lifecycleKindFromName(String? name) {
  if (name == null) {
    return null;
  }
  for (final kind in ARSessionLifecycleEventKind.values) {
    if (kind.name == name) {
      return kind;
    }
  }
  return null;
}

String _lifecycleKindLabel(ARSessionLifecycleEventKind kind) => switch (kind) {
      ARSessionLifecycleEventKind.sessionStarted => 'Session started',
      ARSessionLifecycleEventKind.sessionPaused => 'Session paused',
      ARSessionLifecycleEventKind.sessionResumed => 'Session resumed',
      ARSessionLifecycleEventKind.sessionInterrupted => 'Session interrupted',
      ARSessionLifecycleEventKind.sessionEnded => 'Session ended',
      ARSessionLifecycleEventKind.permissionDenied => 'Permission denied',
      ARSessionLifecycleEventKind.configurationChanged =>
        'Configuration changed',
      ARSessionLifecycleEventKind.configurationDowngraded =>
        'Configuration downgraded',
      ARSessionLifecycleEventKind.nativeError => 'Native error',
      ARSessionLifecycleEventKind.anchorPlaced => 'Anchor placed',
      ARSessionLifecycleEventKind.anchorRemoved => 'Anchor removed',
      ARSessionLifecycleEventKind.custom => 'Lifecycle event',
    };

String _defaultLifecycleSummaryLabel(ARSessionLifecycleEventKind kind) =>
    _lifecycleKindLabel(kind);

ARSessionHealthSeverity? _severityFromName(String? name) {
  if (name == null) {
    return null;
  }
  for (final severity in ARSessionHealthSeverity.values) {
    if (severity.name == name) {
      return severity;
    }
  }
  return null;
}

String _severityLabel(ARSessionHealthSeverity severity) => switch (severity) {
      ARSessionHealthSeverity.good => 'Good',
      ARSessionHealthSeverity.warning => 'Warning',
      ARSessionHealthSeverity.blocked => 'Blocked',
    };

ARSessionHealthSeverity? _captureDiagnosticsSeverity(
  ARCaptureDiagnostics diagnostics,
) {
  final healthSeverity = diagnostics.sessionHealthAssessment?.severity;
  if (healthSeverity != null) {
    return healthSeverity;
  }
  final readiness = diagnostics.captureCapability?.readiness;
  if (readiness != null) {
    if (readiness.isBlocked) {
      return ARSessionHealthSeverity.blocked;
    }
    if (readiness.isLimited) {
      return ARSessionHealthSeverity.warning;
    }
  }
  if (diagnostics.hasNativeSceneFailure || diagnostics.hasCloudAnchorFailures) {
    return ARSessionHealthSeverity.warning;
  }
  return null;
}
