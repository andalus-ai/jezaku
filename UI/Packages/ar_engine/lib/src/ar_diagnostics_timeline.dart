import 'dart:collection';

import 'package:collection/collection.dart';

import 'ar_capture_diagnostics.dart';
import 'ar_session_health_assessment.dart';

part 'diagnostics_timeline/session_lifecycle_event.dart';
part 'diagnostics_timeline/timeline_event.dart';
part 'diagnostics_timeline/timeline_query.dart';
part 'diagnostics_timeline/timeline_facet.dart';
part 'diagnostics_timeline/timeline_query_result.dart';
part 'diagnostics_timeline/timeline.dart';
part 'diagnostics_timeline/capture_diagnostics_extensions.dart';
part 'diagnostics_timeline/timeline_labels.dart';
part 'diagnostics_timeline/timeline_value_helpers.dart';

enum ARDiagnosticsTimelineEventType {
  sessionHealth,
  captureDiagnostics,
  sessionLifecycle,
}

enum ARDiagnosticsTimelineFacetKind {
  type,
  severity,
  source,
  session,
}

const Object _timelineQueryUnset = Object();
const _deepEquality = DeepCollectionEquality();
