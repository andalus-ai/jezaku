part of '../ar_diagnostics_timeline.dart';

class ARDiagnosticsTimeline {
  ARDiagnosticsTimeline({this.capacity = 32})
      : assert(capacity > 0, 'capacity must be positive');

  factory ARDiagnosticsTimeline.fromMap(
    Map<dynamic, dynamic> map, {
    int? capacity,
  }) {
    final timeline = ARDiagnosticsTimeline(
      capacity: capacity ?? _positiveInt(map['capacity'], 32),
    );
    final entries = map['entries'];
    if (entries is Iterable) {
      timeline.putAll(entries.map(ARDiagnosticsTimelineEvent.tryFromMap));
    }
    return timeline;
  }

  factory ARDiagnosticsTimeline.fromValues(
    Iterable<ARDiagnosticsTimelineEvent> values, {
    int capacity = 32,
  }) {
    final timeline = ARDiagnosticsTimeline(capacity: capacity);
    timeline.putAll(values);
    return timeline;
  }

  factory ARDiagnosticsTimeline.merged(
    Iterable<ARDiagnosticsTimeline> timelines, {
    int? capacity,
  }) {
    final sources = timelines.toList(growable: false);
    final indexedEvents = <_IndexedTimelineEvent>[];
    var index = 0;
    for (final timeline in sources) {
      for (final event in timeline.values) {
        indexedEvents.add(_IndexedTimelineEvent(event, index));
        index += 1;
      }
    }
    indexedEvents.sort(_compareIndexedTimelineEvents);
    return ARDiagnosticsTimeline.fromValues(
      indexedEvents.map((entry) => entry.event),
      capacity: capacity ?? _mergedTimelineCapacity(sources),
    );
  }

  final int capacity;
  final LinkedHashMap<String, ARDiagnosticsTimelineEvent> _entries =
      LinkedHashMap<String, ARDiagnosticsTimelineEvent>();

  int get length => _entries.length;

  bool get isEmpty => _entries.isEmpty;

  bool get isNotEmpty => _entries.isNotEmpty;

  List<ARDiagnosticsTimelineEvent> get values =>
      List<ARDiagnosticsTimelineEvent>.unmodifiable(_entries.values);

  List<ARDiagnosticsTimelineEvent> get newestFirst =>
      List<ARDiagnosticsTimelineEvent>.unmodifiable(
        _entries.values.toList().reversed,
      );

  List<ARDiagnosticsTimelineEvent> get warningValues =>
      List<ARDiagnosticsTimelineEvent>.unmodifiable(
        _entries.values.where((entry) => entry.isWarning),
      );

  List<ARDiagnosticsTimelineEvent> get blockedValues =>
      List<ARDiagnosticsTimelineEvent>.unmodifiable(
        _entries.values.where((entry) => entry.isBlocked),
      );

  int get warningCount => warningValues.length;

  int get blockedCount => blockedValues.length;

  int get goodCount => _entries.values.where((entry) => entry.isGood).length;

  ARDiagnosticsTimelineEvent? get latest =>
      _entries.isEmpty ? null : _entries.values.last;

  ARDiagnosticsTimelineEvent? get latestWarning =>
      _latestWhere((entry) => entry.isWarning);

  ARDiagnosticsTimelineEvent? operator [](String key) => _entries[key];

  bool containsKey(String key) => _entries.containsKey(key);

  void put(ARDiagnosticsTimelineEvent event) {
    final key = event.cacheKey;
    _entries.remove(key);
    _entries[key] = event;
    while (_entries.length > capacity) {
      _entries.remove(_entries.keys.first);
    }
  }

  void putAll(Iterable<ARDiagnosticsTimelineEvent?> events) {
    for (final event in events) {
      if (event != null) {
        put(event);
      }
    }
  }

  ARDiagnosticsTimeline mergedWith(
    ARDiagnosticsTimeline other, {
    int? capacity,
  }) =>
      ARDiagnosticsTimeline.merged(
        <ARDiagnosticsTimeline>[this, other],
        capacity: capacity,
      );

  ARDiagnosticsTimelineEvent? latestForSession(String? sessionId) =>
      _latestWhere((entry) => entry.sessionId == sessionId);

  ARDiagnosticsTimelineEvent? latestOfType(
    ARDiagnosticsTimelineEventType type,
  ) =>
      _latestWhere((entry) => entry.type == type);

  List<ARDiagnosticsTimelineEvent> eventsForSession(String? sessionId) =>
      List<ARDiagnosticsTimelineEvent>.unmodifiable(
        _entries.values.where((entry) => entry.sessionId == sessionId),
      );

  List<ARDiagnosticsTimelineEvent> eventsOfType(
    ARDiagnosticsTimelineEventType type,
  ) =>
      List<ARDiagnosticsTimelineEvent>.unmodifiable(
        _entries.values.where((entry) => entry.type == type),
      );

  String get statusLabel {
    if (isEmpty) {
      return 'No AR diagnostics events';
    }
    if (blockedCount > 0) {
      return '$blockedCount blocked AR ${blockedCount == 1 ? 'event' : 'events'}';
    }
    if (warningCount > 0) {
      return '$warningCount AR ${warningCount == 1 ? 'warning' : 'warnings'}';
    }
    return '$length AR ${length == 1 ? 'event' : 'events'} healthy';
  }

  String? get warningCountLabel {
    final warnings = warningCount;
    if (warnings <= 0) {
      return null;
    }
    return '$warnings AR ${warnings == 1 ? 'warning' : 'warnings'}';
  }

  List<String> summaryLabels({int limit = 5}) {
    assert(limit >= 0, 'limit must not be negative');
    return List<String>.unmodifiable(
      newestFirst.take(limit).map((entry) => entry.summaryLabel),
    );
  }

  List<String> displayLabels({int limit = 5, bool warningsOnly = false}) {
    assert(limit >= 0, 'limit must not be negative');
    final source = warningsOnly
        ? newestFirst.where((entry) => entry.isWarning)
        : newestFirst;
    return List<String>.unmodifiable(
      source.take(limit).map((entry) => entry.displayLabel),
    );
  }

  List<String> get searchLabels => List<String>.unmodifiable(
        _uniqueLabels(<String?>[
          statusLabel,
          warningCountLabel,
          ...newestFirst.expand((entry) => entry.searchLabels),
        ]),
      );

  String get searchLabel => _searchLabel(searchLabels);

  bool matchesQuery(String query) => _matchesSearchLabel(searchLabel, query);

  List<ARDiagnosticsTimelineEvent> eventsMatching(
    ARDiagnosticsTimelineQuery query,
  ) {
    final source = query.newestFirst ? newestFirst : values;
    final matches = source.where(query.matches);
    return List<ARDiagnosticsTimelineEvent>.unmodifiable(
      query.limit == null ? matches : matches.take(query.limit!),
    );
  }

  ARDiagnosticsTimelineQueryResult query(
    ARDiagnosticsTimelineQuery criteria,
  ) =>
      ARDiagnosticsTimelineQueryResult(
        query: criteria,
        events: eventsMatching(criteria),
      );

  List<ARDiagnosticsTimelineEvent> eventsMatchingQuery(
    String query, {
    bool newestFirst = true,
  }) =>
      eventsMatching(
        ARDiagnosticsTimelineQuery(
          text: query,
          newestFirst: newestFirst,
        ),
      );

  Map<String, Object?> toMap() => <String, Object?>{
        'capacity': capacity,
        'entries': <Map<String, Object?>>[
          for (final event in _entries.values) event.toMap(),
        ],
      };

  ARDiagnosticsTimelineEvent? remove(String key) => _entries.remove(key);

  int removeWhere(bool Function(ARDiagnosticsTimelineEvent event) test) {
    final keysToRemove = <String>[
      for (final entry in _entries.entries)
        if (test(entry.value)) entry.key,
    ];
    for (final key in keysToRemove) {
      _entries.remove(key);
    }
    return keysToRemove.length;
  }

  int pruneOlderThan(DateTime cutoff) {
    final utcCutoff = cutoff.toUtc();
    return removeWhere(
      (event) => event.recordedAt.toUtc().isBefore(utcCutoff),
    );
  }

  int pruneStale({
    required DateTime now,
    required Duration maxAge,
  }) {
    assert(!maxAge.isNegative, 'maxAge must not be negative');
    return pruneOlderThan(now.toUtc().subtract(maxAge));
  }

  void clear() {
    _entries.clear();
  }

  ARDiagnosticsTimelineEvent? _latestWhere(
    bool Function(ARDiagnosticsTimelineEvent event) test,
  ) {
    for (final event in _entries.values.toList().reversed) {
      if (test(event)) {
        return event;
      }
    }
    return null;
  }
}
