import 'package:jejaku/features/ar_objects/models/spatial_object_type.dart';

/// What happens when an interaction is accepted. A plain description: the
/// host decides how to carry it out, so an object can never run code.
sealed class SpatialAction {
  const SpatialAction();

  SpatialActionKind get kind;
}

/// Play the object's video (a frame's recording, a mascot's clip).
final class PlayMediaAction extends SpatialAction {
  const PlayMediaAction({this.mediaId});

  /// A specific media item. Null means the object's own media.
  final String? mediaId;

  @override
  SpatialActionKind get kind => SpatialActionKind.playMedia;

  @override
  bool operator ==(Object other) =>
      other is PlayMediaAction && other.mediaId == mediaId;

  @override
  int get hashCode => Object.hash(kind, mediaId);
}

/// Play a motion clip or idle preset on the object's 3D model.
final class PlayAnimationAction extends SpatialAction {
  const PlayAnimationAction({this.clip, this.loop = false});

  /// Clip name or index key from the model's animation info. Null means the
  /// model's default clip.
  final String? clip;
  final bool loop;

  @override
  SpatialActionKind get kind => SpatialActionKind.playAnimation;

  @override
  bool operator ==(Object other) =>
      other is PlayAnimationAction && other.clip == clip && other.loop == loop;

  @override
  int get hashCode => Object.hash(kind, clip, loop);
}

/// Open the object's detail sheet.
final class OpenDetailsAction extends SpatialAction {
  const OpenDetailsAction();

  @override
  SpatialActionKind get kind => SpatialActionKind.openDetails;

  @override
  bool operator ==(Object other) => other is OpenDetailsAction;

  @override
  int get hashCode => kind.hashCode;
}

/// Open a web page. Never opened without the person's confirmation.
final class OpenLinkAction extends SpatialAction {
  const OpenLinkAction(this.uri);

  final Uri uri;

  /// Only plain https links to a named host, without embedded credentials.
  bool get isSafe =>
      uri.scheme == 'https' && uri.host.isNotEmpty && uri.userInfo.isEmpty;

  @override
  SpatialActionKind get kind => SpatialActionKind.openLink;

  @override
  bool operator ==(Object other) => other is OpenLinkAction && other.uri == uri;

  @override
  int get hashCode => Object.hash(kind, uri);
}

/// Start guidance to another object or place (a direction arrow's target).
final class NavigateToAction extends SpatialAction {
  NavigateToAction(this.targetId) {
    if (targetId.trim().isEmpty) {
      throw ArgumentError.value(targetId, 'targetId', 'Must not be blank.');
    }
  }

  final String targetId;

  @override
  SpatialActionKind get kind => SpatialActionKind.navigateTo;

  @override
  bool operator ==(Object other) =>
      other is NavigateToAction && other.targetId == targetId;

  @override
  int get hashCode => Object.hash(kind, targetId);
}

/// A namespaced action the object's type declares (`acme.collect_stamp`).
final class CustomAction extends SpatialAction {
  const CustomAction(this.id, {this.payload = const <String, Object?>{}});

  final String id;
  final Map<String, Object?> payload;

  @override
  SpatialActionKind get kind => SpatialActionKind.custom;

  @override
  bool operator ==(Object other) =>
      other is CustomAction && other.id == id && _sameMap(other.payload, payload);

  @override
  int get hashCode => Object.hash(kind, id, payload.length);
}

bool _sameMap(Map<String, Object?> a, Map<String, Object?> b) {
  if (a.length != b.length) {
    return false;
  }
  for (final entry in a.entries) {
    if (!b.containsKey(entry.key) || b[entry.key] != entry.value) {
      return false;
    }
  }
  return true;
}
