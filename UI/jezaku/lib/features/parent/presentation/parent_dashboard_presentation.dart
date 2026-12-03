import 'package:jejaku/features/parent/models/child_account.dart';

/// Age pre-filled in the "Add child" form, and used when the typed age is not a
/// number.
const defaultChildAge = 10;

/// Radius pre-filled in the "Add geofence" form, and used when the typed radius
/// is not a number.
const defaultGeofenceRadiusMeters = 150;

/// What the parent typed in the "Add child" form once it passed validation.
class ChildDraft {
  const ChildDraft({
    required this.name,
    required this.age,
  });

  final String name;
  final int age;
}

/// What the parent typed in the "Add geofence" form once it passed validation.
class GeofenceDraft {
  const GeofenceDraft({
    required this.name,
    required this.radiusMeters,
    required this.type,
  });

  final String name;
  final int radiusMeters;
  final GeoFenceType type;
}

/// Validates the "Add child" form: the name is required (trimmed), an age that
/// is not a number falls back to [defaultChildAge].
///
/// Returns null while the name is missing so the form can show its error.
ChildDraft? buildChildDraft({
  required String name,
  required String ageText,
}) {
  final trimmedName = name.trim();
  if (trimmedName.isEmpty) {
    return null;
  }
  return ChildDraft(
    name: trimmedName,
    age: int.tryParse(ageText.trim()) ?? defaultChildAge,
  );
}

/// Validates the "Add geofence" form: the name is required (trimmed), a radius
/// that is not a number falls back to [defaultGeofenceRadiusMeters].
///
/// Returns null while the name is missing so the form can show its error. The
/// controller clamps the radius to its own limits when the geofence is added.
GeofenceDraft? buildGeofenceDraft({
  required String name,
  required String radiusText,
  required GeoFenceType type,
}) {
  final trimmedName = name.trim();
  if (trimmedName.isEmpty) {
    return null;
  }
  return GeofenceDraft(
    name: trimmedName,
    radiusMeters:
        int.tryParse(radiusText.trim()) ?? defaultGeofenceRadiusMeters,
    type: type,
  );
}

/// "1h 5m" from an hour up, "37m" below.
String formatDuration(Duration duration) {
  if (duration.inHours > 0) {
    final minutes = duration.inMinutes.remainder(60);
    return '${duration.inHours}h ${minutes}m';
  }
  return '${duration.inMinutes}m';
}

/// The letter shown in a child's avatar; a placeholder for an empty name.
String childInitial(String name) {
  if (name.isEmpty) {
    return '?';
  }
  return String.fromCharCode(name.runes.first);
}

/// "Online now" or "Last active 5 min ago".
String childPresenceLabel(ChildAccount child) {
  return child.isOnline
      ? 'Online now'
      : 'Last active ${child.lastActiveLabel}';
}

/// How much of today's limit is used, from 0 to 1. A missing limit counts as
/// nothing used rather than dividing by zero.
double screenTimeProgress({required Duration used, required Duration limit}) {
  if (limit.inMinutes <= 0) {
    return 0;
  }
  return (used.inMinutes / limit.inMinutes).clamp(0.0, 1.0);
}

/// "37m / 45m".
String screenTimeLabel({required Duration used, required Duration limit}) {
  return '${used.inMinutes}m / ${limit.inMinutes}m';
}

/// "Safe zone" or "Alert zone".
String geofenceTypeLabel(GeoFenceType type) {
  return switch (type) {
    GeoFenceType.safe => 'Safe zone',
    GeoFenceType.alert => 'Alert zone',
  };
}

/// "150 m radius".
String geofenceRadiusLabel(GeoFence zone) => '${zone.radiusMeters} m radius';

/// The question the parent answers when a child asks for more screen time.
String extensionRequestMessage(ChildAccount child) {
  return '${child.name} is asking for 15 more minutes today.';
}

String extensionDeniedMessage(ChildAccount child) {
  return '${child.name} extension denied.';
}

String extensionApprovedMessage(ChildAccount child) {
  return '${child.name} extension approved.';
}

String childProfileAddedMessage(ChildDraft draft) {
  return '${draft.name} child profile added.';
}

String geofenceAddedMessage(GeofenceDraft draft) {
  return '${draft.name} geofence added.';
}
