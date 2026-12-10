part of '../ar_diagnostics_timeline.dart';

class ARDiagnosticsTimelineQueryResult {
  ARDiagnosticsTimelineQueryResult({
    this.query,
    Iterable<ARDiagnosticsTimelineEvent> events = const [],
  }) : events = List<ARDiagnosticsTimelineEvent>.unmodifiable(events);

  factory ARDiagnosticsTimelineQueryResult.fromMap(
    Map<dynamic, dynamic> map,
  ) {
    final entries = map['events'];
    final queryMap = map['query'];
    return ARDiagnosticsTimelineQueryResult(
      query:
          queryMap is Map ? ARDiagnosticsTimelineQuery.fromMap(queryMap) : null,
      events: entries is Iterable
          ? entries.map(ARDiagnosticsTimelineEvent.tryFromMap).whereType()
          : const <ARDiagnosticsTimelineEvent>[],
    );
  }

  final ARDiagnosticsTimelineQuery? query;
  final List<ARDiagnosticsTimelineEvent> events;

  int get length => events.length;

  bool get isEmpty => events.isEmpty;

  bool get isNotEmpty => events.isNotEmpty;

  List<ARDiagnosticsTimelineEvent> get warningValues =>
      List<ARDiagnosticsTimelineEvent>.unmodifiable(
        events.where((entry) => entry.isWarning),
      );

  List<ARDiagnosticsTimelineEvent> get blockedValues =>
      List<ARDiagnosticsTimelineEvent>.unmodifiable(
        events.where((entry) => entry.isBlocked),
      );

  int get warningCount => warningValues.length;

  int get blockedCount => blockedValues.length;

  int get goodCount => events.where((entry) => entry.isGood).length;

  int get unknownSeverityCount =>
      events.where((entry) => entry.severity == null).length;

  Map<ARDiagnosticsTimelineEventType, int> get typeCounts =>
      _countBy<ARDiagnosticsTimelineEventType>(
        events,
        (entry) => entry.type,
      );

  Map<ARSessionHealthSeverity, int> get severityCounts =>
      _countByOptional<ARSessionHealthSeverity>(
        events,
        (entry) => entry.severity,
      );

  Map<String, int> get sourceCounts => _countBy<String>(
        events,
        (entry) => entry.source,
      );

  Map<String?, int> get sessionCounts => _countBy<String?>(
        events,
        (entry) => entry.sessionId,
      );

  ARDiagnosticsTimelineEvent? get latest => _latestEventWhere(
        events,
        (_) => true,
      );

  ARDiagnosticsTimelineEvent? get latestWarning => _latestEventWhere(
        events,
        (entry) => entry.isWarning,
      );

  ARDiagnosticsTimelineEvent? latestForSession(String? sessionId) =>
      _latestEventWhere(events, (entry) => entry.sessionId == sessionId);

  ARDiagnosticsTimelineEvent? latestOfType(
    ARDiagnosticsTimelineEventType type,
  ) =>
      _latestEventWhere(events, (entry) => entry.type == type);

  List<ARDiagnosticsTimelineEvent> eventsForSession(String? sessionId) =>
      List<ARDiagnosticsTimelineEvent>.unmodifiable(
        events.where((entry) => entry.sessionId == sessionId),
      );

  List<ARDiagnosticsTimelineEvent> eventsOfType(
    ARDiagnosticsTimelineEventType type,
  ) =>
      List<ARDiagnosticsTimelineEvent>.unmodifiable(
        events.where((entry) => entry.type == type),
      );

  String get statusLabel {
    final hasQueryFilters = query?.hasFilters ?? false;
    final qualifier = hasQueryFilters ? 'matching ' : '';
    if (isEmpty) {
      return hasQueryFilters
          ? 'No AR diagnostics matches'
          : 'No AR diagnostics events';
    }
    if (blockedCount > 0) {
      return '$blockedCount ${qualifier}blocked AR '
          '${blockedCount == 1 ? 'event' : 'events'}';
    }
    if (warningCount > 0) {
      return '$warningCount ${qualifier}AR '
          '${warningCount == 1 ? 'warning' : 'warnings'}';
    }
    return '$length ${qualifier}AR '
        '${length == 1 ? 'event' : 'events'} healthy';
  }

  String? get warningCountLabel {
    final warnings = warningCount;
    if (warnings <= 0) {
      return null;
    }
    final qualifier = query?.hasFilters ?? false ? 'matching ' : '';
    return '$warnings ${qualifier}AR '
        '${warnings == 1 ? 'warning' : 'warnings'}';
  }

  List<String> typeCountLabels({int limit = 5}) {
    assert(limit >= 0, 'limit must not be negative');
    return _countLabels<ARDiagnosticsTimelineEventType>(
      typeCounts,
      _eventTypeLabel,
      limit: limit,
    );
  }

  List<String> severityCountLabels({int limit = 5}) {
    assert(limit >= 0, 'limit must not be negative');
    final labels = _countLabels<ARSessionHealthSeverity>(
      severityCounts,
      _severityLabel,
      limit: limit,
    );
    if (unknownSeverityCount <= 0 || labels.length >= limit) {
      return labels;
    }
    return List<String>.unmodifiable(
      <String>[
        ...labels,
        'Unknown ($unknownSeverityCount)',
      ],
    );
  }

  List<String> sourceCountLabels({int limit = 5}) {
    assert(limit >= 0, 'limit must not be negative');
    return _countLabels<String>(
      sourceCounts,
      (source) => source,
      limit: limit,
    );
  }

  List<String> sessionCountLabels({int limit = 5}) {
    assert(limit >= 0, 'limit must not be negative');
    return _countLabels<String?>(
      sessionCounts,
      (sessionId) => sessionId ?? 'Sessionless',
      limit: limit,
    );
  }

  List<ARDiagnosticsTimelineFacet> facets({int limitPerKind = 5}) {
    assert(limitPerKind >= 0, 'limitPerKind must not be negative');
    if (limitPerKind == 0) {
      return const <ARDiagnosticsTimelineFacet>[];
    }
    final baseQuery = query ?? const ARDiagnosticsTimelineQuery();
    final facets = <ARDiagnosticsTimelineFacet>[];
    for (final entry in typeCounts.entries.take(limitPerKind)) {
      facets.add(
        ARDiagnosticsTimelineFacet(
          kind: ARDiagnosticsTimelineFacetKind.type,
          value: entry.key.name,
          label: _eventTypeLabel(entry.key),
          count: entry.value,
          query: baseQuery.copyWith(type: entry.key),
        ),
      );
    }
    var severityFacetCount = 0;
    for (final entry in severityCounts.entries.take(limitPerKind)) {
      severityFacetCount += 1;
      facets.add(
        ARDiagnosticsTimelineFacet(
          kind: ARDiagnosticsTimelineFacetKind.severity,
          value: entry.key.name,
          label: _severityLabel(entry.key),
          count: entry.value,
          query: baseQuery.copyWith(
            severity: entry.key,
            unknownSeverityOnly: false,
          ),
        ),
      );
    }
    if (unknownSeverityCount > 0 && severityFacetCount < limitPerKind) {
      facets.add(
        ARDiagnosticsTimelineFacet(
          kind: ARDiagnosticsTimelineFacetKind.severity,
          value: 'unknown',
          label: 'Unknown',
          count: unknownSeverityCount,
          query: baseQuery.copyWith(
            severity: null,
            unknownSeverityOnly: true,
          ),
        ),
      );
    }
    for (final entry in sourceCounts.entries.take(limitPerKind)) {
      facets.add(
        ARDiagnosticsTimelineFacet(
          kind: ARDiagnosticsTimelineFacetKind.source,
          value: entry.key,
          label: entry.key,
          count: entry.value,
          query: baseQuery.copyWith(source: entry.key),
        ),
      );
    }
    for (final entry in sessionCounts.entries.take(limitPerKind)) {
      facets.add(
        ARDiagnosticsTimelineFacet(
          kind: ARDiagnosticsTimelineFacetKind.session,
          value: entry.key ?? 'sessionless',
          label: entry.key ?? 'Sessionless',
          count: entry.value,
          query: baseQuery.copyWith(
            sessionId: entry.key,
            sessionlessOnly: entry.key == null,
          ),
        ),
      );
    }
    return List<ARDiagnosticsTimelineFacet>.unmodifiable(facets);
  }

  List<ARDiagnosticsTimelineFacet> facetsOfKind(
    ARDiagnosticsTimelineFacetKind kind, {
    int limit = 5,
  }) {
    assert(limit >= 0, 'limit must not be negative');
    return List<ARDiagnosticsTimelineFacet>.unmodifiable(
      facets(limitPerKind: limit).where((facet) => facet.kind == kind),
    );
  }

  List<String> facetLabels({int limitPerKind = 5}) {
    assert(limitPerKind >= 0, 'limitPerKind must not be negative');
    return List<String>.unmodifiable(
      facets(limitPerKind: limitPerKind).map((facet) => facet.countLabel),
    );
  }

  List<String> summaryLabels({int limit = 5}) {
    assert(limit >= 0, 'limit must not be negative');
    return List<String>.unmodifiable(
      events.take(limit).map((entry) => entry.summaryLabel),
    );
  }

  List<String> displayLabels({int limit = 5, bool warningsOnly = false}) {
    assert(limit >= 0, 'limit must not be negative');
    final source =
        warningsOnly ? events.where((entry) => entry.isWarning) : events;
    return List<String>.unmodifiable(
      source.take(limit).map((entry) => entry.displayLabel),
    );
  }

  List<String> get searchLabels => List<String>.unmodifiable(
        _uniqueLabels(<String?>[
          statusLabel,
          warningCountLabel,
          ...typeCountLabels(),
          ...severityCountLabels(),
          ...sourceCountLabels(),
          ...sessionCountLabels(),
          ...events.expand((entry) => entry.searchLabels),
        ]),
      );

  String get searchLabel => _searchLabel(searchLabels);

  bool matchesQuery(String query) => _matchesSearchLabel(searchLabel, query);

  Map<String, Object?> toMap() => <String, Object?>{
        'query': query?.toMap(),
        'counts': <String, Object?>{
          'total': length,
          'warnings': warningCount,
          'blocked': blockedCount,
          'good': goodCount,
          'unknownSeverity': unknownSeverityCount,
        },
        'typeCounts': _stringKeyedCountMap<ARDiagnosticsTimelineEventType>(
          typeCounts,
          (type) => type.name,
        ),
        'severityCounts': _stringKeyedCountMap<ARSessionHealthSeverity>(
          severityCounts,
          (severity) => severity.name,
        ),
        'sourceCounts': sourceCounts,
        'sessionCounts': _stringKeyedCountMap<String?>(
          sessionCounts,
          (sessionId) => sessionId ?? 'sessionless',
        ),
        'facets': <Map<String, Object?>>[
          for (final facet in facets()) facet.toMap(),
        ],
        'events': <Map<String, Object?>>[
          for (final event in events) event.toMap(),
        ],
      };

  @override
  bool operator ==(Object other) =>
      other is ARDiagnosticsTimelineQueryResult &&
      query == other.query &&
      _listEquals(events, other.events);

  @override
  int get hashCode => Object.hash(query, Object.hashAll(events));

  @override
  String toString() => 'ARDiagnosticsTimelineQueryResult('
      'events:$length status:$statusLabel)';
}
