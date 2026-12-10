part of '../ar_diagnostics_timeline.dart';

extension ARCaptureDiagnosticsTimelineEvents on ARCaptureDiagnostics {
  List<ARDiagnosticsTimelineEvent> toTimelineEvents({
    bool includeLifecycleEvents = false,
  }) =>
      List<ARDiagnosticsTimelineEvent>.unmodifiable(
        <ARDiagnosticsTimelineEvent>[
          if (includeLifecycleEvents)
            for (final lifecycleEvent in toSessionLifecycleEvents())
              ARDiagnosticsTimelineEvent.fromSessionLifecycle(lifecycleEvent),
          ARDiagnosticsTimelineEvent.fromCaptureDiagnostics(this),
        ],
      );

  List<ARSessionLifecycleEvent> toSessionLifecycleEvents() {
    final startedAt = sessionStartedAt;
    final eventAt = _diagnosticsLifecycleEventTime(this);
    final unsupportedFeatureKeys =
        unsupportedSessionFeatureKeys.toSet().toList()..sort();
    return List<ARSessionLifecycleEvent>.unmodifiable(
      <ARSessionLifecycleEvent>[
        if (startedAt != null)
          ARSessionLifecycleEvent.create(
            kind: ARSessionLifecycleEventKind.sessionStarted,
            occurredAt: startedAt,
            source: source,
            sessionId: sessionId,
            severity: ARSessionHealthSeverity.good,
            metadata: <String, Object?>{
              'captureSource': source,
              'capturedAt': capturedAt,
            },
          ),
        if (unsupportedFeatureKeys.isNotEmpty)
          ARSessionLifecycleEvent.create(
            kind: ARSessionLifecycleEventKind.configurationDowngraded,
            occurredAt: eventAt,
            source: source,
            sessionId: sessionId,
            summaryLabel: 'Configuration downgraded',
            detailLabel: unsupportedSessionFeatureCountLabel,
            severity: ARSessionHealthSeverity.warning,
            code: 'unsupported_session_features',
            metadata: <String, Object?>{
              'captureSource': source,
              'unsupportedFeatureKeys': unsupportedFeatureKeys,
              'unsupportedFeatureKeysLabel': unsupportedFeatureKeys.join(', '),
              'capturedAt': capturedAt,
            },
          ),
        if (hasNativeSceneFailure)
          ARSessionLifecycleEvent.create(
            kind: ARSessionLifecycleEventKind.nativeError,
            occurredAt: eventAt,
            source: source,
            sessionId: sessionId,
            summaryLabel: 'Native AR scene sync failed',
            detailLabel: nativeSceneFailureMessage ?? detailStatusLabel,
            severity: ARSessionHealthSeverity.warning,
            code: 'native_scene_failure',
            metadata: <String, Object?>{
              'captureSource': source,
              'activeMemoryCount': activeMemoryCount,
              'sceneChangeCount': sceneChangeCount,
              'capturedAt': capturedAt,
            },
          ),
        if (hasCloudAnchorFailures)
          ARSessionLifecycleEvent.create(
            kind: ARSessionLifecycleEventKind.nativeError,
            occurredAt: eventAt,
            source: source,
            sessionId: sessionId,
            summaryLabel: 'Cloud anchor sync failed',
            detailLabel: cloudAnchorStatusLabel,
            severity: ARSessionHealthSeverity.warning,
            code: 'cloud_anchor_failure',
            metadata: <String, Object?>{
              'captureSource': source,
              'cloudAnchorsEnabled': cloudAnchorsEnabled,
              'capturedAt': capturedAt,
            },
          ),
      ],
    );
  }
}

extension ARCaptureDiagnosticsMemoryCacheTimeline
    on ARCaptureDiagnosticsMemoryCache {
  ARDiagnosticsTimeline toTimeline({
    int? capacity,
    bool syncableOnly = false,
    bool includeLifecycleEvents = false,
  }) {
    final diagnostics = syncableOnly ? syncableValues : values;
    return ARDiagnosticsTimeline.fromValues(
      diagnostics.expand(
        (diagnostics) => diagnostics.toTimelineEvents(
          includeLifecycleEvents: includeLifecycleEvents,
        ),
      ),
      capacity: capacity ??
          (includeLifecycleEvents
              ? this.capacity * _captureDiagnosticsTimelineEventCapacityFactor
              : this.capacity),
    );
  }
}

const _captureDiagnosticsTimelineEventCapacityFactor = 5;
