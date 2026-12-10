part of '../ar_diagnostics_timeline.dart';

class ARDiagnosticsTimelineEvent {
  const ARDiagnosticsTimelineEvent({
    required this.type,
    required this.recordedAt,
    required this.source,
    required this.summaryLabel,
    this.sessionId,
    this.detailLabel,
    this.severity,
    this.sessionHealthAssessment,
    this.captureDiagnostics,
    this.sessionLifecycleEvent,
  });

  factory ARDiagnosticsTimelineEvent.fromHealthAssessment(
    ARSessionHealthAssessment assessment, {
    String source = 'session_health',
    String? sessionId,
  }) =>
      ARDiagnosticsTimelineEvent(
        type: ARDiagnosticsTimelineEventType.sessionHealth,
        recordedAt: assessment.snapshot.sampledAt,
        source: source,
        sessionId: sessionId,
        summaryLabel: assessment.hudLabel,
        detailLabel: assessment.detailLabel,
        severity: assessment.severity,
        sessionHealthAssessment: assessment,
      );

  factory ARDiagnosticsTimelineEvent.fromCaptureDiagnostics(
    ARCaptureDiagnostics diagnostics,
  ) =>
      ARDiagnosticsTimelineEvent(
        type: ARDiagnosticsTimelineEventType.captureDiagnostics,
        recordedAt: diagnostics.capturedAt,
        source: diagnostics.source,
        sessionId: diagnostics.sessionId,
        summaryLabel: diagnostics.summaryLabel,
        detailLabel: diagnostics.captureReadinessGuidanceLabel ??
            diagnostics.detailStatusLabel,
        severity: _captureDiagnosticsSeverity(diagnostics),
        captureDiagnostics: diagnostics,
      );

  factory ARDiagnosticsTimelineEvent.fromSessionLifecycle(
    ARSessionLifecycleEvent event,
  ) =>
      ARDiagnosticsTimelineEvent(
        type: ARDiagnosticsTimelineEventType.sessionLifecycle,
        recordedAt: event.occurredAt,
        source: event.source,
        sessionId: event.sessionId,
        summaryLabel: event.summaryLabel,
        detailLabel: event.detailLabel,
        severity: event.severity,
        sessionLifecycleEvent: event,
      );

  factory ARDiagnosticsTimelineEvent.fromMap(Map<dynamic, dynamic> map) {
    final sessionHealthAssessment = _healthAssessment(
      map['sessionHealthAssessment'],
    );
    final captureDiagnostics = ARCaptureDiagnostics.tryFromMap(
      map['captureDiagnostics'],
    );
    final sessionLifecycleEvent = ARSessionLifecycleEvent.tryFromMap(
      map['sessionLifecycleEvent'],
    );
    final type = _eventTypeFromName(map['type'] as String?) ??
        (captureDiagnostics != null
            ? ARDiagnosticsTimelineEventType.captureDiagnostics
            : sessionLifecycleEvent != null
                ? ARDiagnosticsTimelineEventType.sessionLifecycle
                : ARDiagnosticsTimelineEventType.sessionHealth);
    final recordedAt = _dateTime(map['recordedAt']) ??
        sessionHealthAssessment?.snapshot.sampledAt ??
        captureDiagnostics?.capturedAt ??
        sessionLifecycleEvent?.occurredAt ??
        ARCaptureDiagnostics.unknownCapturedAt;
    final source = _string(
      map['source'],
      captureDiagnostics?.source ??
          sessionLifecycleEvent?.source ??
          'ar_engine',
    );
    final summaryLabel = _string(
      map['summaryLabel'],
      captureDiagnostics?.summaryLabel ??
          sessionLifecycleEvent?.summaryLabel ??
          sessionHealthAssessment?.hudLabel ??
          _defaultSummaryLabel(type),
    );
    final detailLabel = _nullableString(map['detailLabel']) ??
        captureDiagnostics?.captureReadinessGuidanceLabel ??
        sessionLifecycleEvent?.detailLabel ??
        sessionHealthAssessment?.detailLabel;
    return ARDiagnosticsTimelineEvent(
      type: type,
      recordedAt: recordedAt,
      source: source,
      sessionId:
          _nullableString(map['sessionId']) ?? captureDiagnostics?.sessionId,
      summaryLabel: summaryLabel,
      detailLabel: detailLabel,
      severity: _severityFromName(map['severity'] as String?) ??
          sessionHealthAssessment?.severity ??
          sessionLifecycleEvent?.severity ??
          (captureDiagnostics == null
              ? null
              : _captureDiagnosticsSeverity(captureDiagnostics)),
      sessionHealthAssessment: sessionHealthAssessment,
      captureDiagnostics: captureDiagnostics,
      sessionLifecycleEvent: sessionLifecycleEvent,
    );
  }

  static ARDiagnosticsTimelineEvent? tryFromMap(Object? value) {
    if (value is! Map) {
      return null;
    }
    try {
      return ARDiagnosticsTimelineEvent.fromMap(value);
    } on Object {
      return null;
    }
  }

  final ARDiagnosticsTimelineEventType type;
  final DateTime recordedAt;
  final String source;
  final String? sessionId;
  final String summaryLabel;
  final String? detailLabel;
  final ARSessionHealthSeverity? severity;
  final ARSessionHealthAssessment? sessionHealthAssessment;
  final ARCaptureDiagnostics? captureDiagnostics;
  final ARSessionLifecycleEvent? sessionLifecycleEvent;

  bool get isWarning {
    final activeSeverity = severity;
    return activeSeverity != null &&
        activeSeverity != ARSessionHealthSeverity.good;
  }

  bool get isGood => severity == ARSessionHealthSeverity.good;

  bool get isBlocked => severity == ARSessionHealthSeverity.blocked;

  bool get isSessionHealth =>
      type == ARDiagnosticsTimelineEventType.sessionHealth;

  bool get isCaptureDiagnostics =>
      type == ARDiagnosticsTimelineEventType.captureDiagnostics;

  bool get isSessionLifecycle =>
      type == ARDiagnosticsTimelineEventType.sessionLifecycle;

  String get typeLabel => switch (type) {
        ARDiagnosticsTimelineEventType.sessionHealth => 'Session health',
        ARDiagnosticsTimelineEventType.captureDiagnostics =>
          'Capture diagnostics',
        ARDiagnosticsTimelineEventType.sessionLifecycle => 'Session lifecycle',
      };

  String? get severityLabel {
    final activeSeverity = severity;
    return activeSeverity == null
        ? null
        : switch (activeSeverity) {
            ARSessionHealthSeverity.good => 'Good',
            ARSessionHealthSeverity.warning => 'Warning',
            ARSessionHealthSeverity.blocked => 'Blocked',
          };
  }

  String get displayLabel {
    final activeSeverityLabel = severityLabel;
    return activeSeverityLabel == null
        ? '$typeLabel: $summaryLabel'
        : '$typeLabel: $summaryLabel ($activeSeverityLabel)';
  }

  String get cacheKey {
    final sessionPart =
        sessionId == null || sessionId!.isEmpty ? 'sessionless' : sessionId!;
    return '${type.name}:$source:$sessionPart:'
        '${recordedAt.toUtc().toIso8601String()}:$summaryLabel';
  }

  List<String> get metadataLabels => List<String>.unmodifiable(
        _uniqueLabels(<String?>[
          typeLabel,
          summaryLabel,
          detailLabel,
          severity == null ? null : 'AR ${severity!.name}',
          ...?captureDiagnostics?.metadataLabels,
          ...?sessionLifecycleEvent?.metadataLabels,
        ]),
      );

  List<String> get searchLabels => List<String>.unmodifiable(
        _uniqueLabels(<String?>[
          displayLabel,
          typeLabel,
          source,
          sessionId,
          summaryLabel,
          detailLabel,
          severityLabel,
          sessionHealthAssessment?.primaryIssue?.name,
          sessionHealthAssessment?.primaryGuidance?.actionLabel,
          sessionHealthAssessment?.primaryGuidance?.message,
          captureDiagnostics?.sessionReadiness?.label,
          captureDiagnostics?.sessionReadiness?.detailLabel,
          captureDiagnostics?.nativePlacementReadiness?.label,
          captureDiagnostics?.nativePlacementReadiness?.detailLabel,
          captureDiagnostics?.captureCapability?.readiness?.label,
          captureDiagnostics?.captureCapability?.readiness?.detailLabel,
          captureDiagnostics?.captureCapability?.readiness?.primaryIssue?.name,
          captureDiagnostics?.captureCapability?.readinessGuidanceLabel,
          sessionLifecycleEvent?.kind.name,
          sessionLifecycleEvent?.kindLabel,
          sessionLifecycleEvent?.code,
          ...metadataLabels,
        ]),
      );

  String get searchLabel => _searchLabel(searchLabels);

  bool matchesQuery(String query) => _matchesSearchLabel(searchLabel, query);

  Map<String, Object?> toMap() => <String, Object?>{
        'type': type.name,
        'recordedAt': recordedAt.toUtc().toIso8601String(),
        'source': source,
        'sessionId': sessionId,
        'summaryLabel': summaryLabel,
        'detailLabel': detailLabel,
        'severity': severity?.name,
        'sessionHealthAssessment': sessionHealthAssessment?.toMap(),
        'captureDiagnostics': captureDiagnostics?.toMap(),
        'sessionLifecycleEvent': sessionLifecycleEvent?.toMap(),
      };

  @override
  bool operator ==(Object other) =>
      other is ARDiagnosticsTimelineEvent &&
      type == other.type &&
      recordedAt == other.recordedAt &&
      source == other.source &&
      sessionId == other.sessionId &&
      summaryLabel == other.summaryLabel &&
      detailLabel == other.detailLabel &&
      severity == other.severity &&
      sessionHealthAssessment == other.sessionHealthAssessment &&
      captureDiagnostics == other.captureDiagnostics &&
      sessionLifecycleEvent == other.sessionLifecycleEvent;

  @override
  int get hashCode => Object.hash(
        type,
        recordedAt,
        source,
        sessionId,
        summaryLabel,
        detailLabel,
        severity,
        sessionHealthAssessment,
        captureDiagnostics,
        sessionLifecycleEvent,
      );

  @override
  String toString() => 'ARDiagnosticsTimelineEvent('
      'type:${type.name} source:$source summary:$summaryLabel)';
}
