/// What a kind of AR object can do. A renderer or a service only offers a
/// behaviour when the object's type declares the capability for it.
enum SpatialCapability {
  /// Shows a still image or plays a video.
  media,

  /// Has motion: idle presets or model clips.
  animation,

  /// Reacts to taps and gestures.
  interaction,

  /// Can be the target of wayfinding (an arrow, a destination marker).
  navigationTarget,
}

/// What a person means, independent of the gesture that expressed it. A tap,
/// a screen-reader double-tap and a switch press all become [activate].
enum SpatialIntent {
  activate,
  select,
  deselect,
  openDetails,
  focus,
  dismiss,

  /// Move, scale or rotate. Only for the owner while editing.
  transform,
}

/// The kinds of thing an interaction can trigger.
enum SpatialActionKind {
  playMedia,
  playAnimation,
  openDetails,
  openLink,
  navigateTo,

  /// A namespaced action declared by the object's type. Unknown ones are
  /// refused, never run.
  custom,
}

extension SpatialActionKindCapability on SpatialActionKind {
  /// The capability an object's type must declare for this action, or null
  /// when any object may offer it.
  SpatialCapability? get requiredCapability => switch (this) {
        SpatialActionKind.playMedia => SpatialCapability.media,
        SpatialActionKind.playAnimation => SpatialCapability.animation,
        SpatialActionKind.navigateTo => SpatialCapability.navigationTarget,
        SpatialActionKind.openDetails ||
        SpatialActionKind.openLink ||
        SpatialActionKind.custom =>
          null,
      };
}

final _typeId = RegExp(r'^[a-z][a-z0-9]*(\.[a-z][a-z0-9_]*)+$');

/// A kind of AR object: a publisher-qualified id (`jezaku.frame`,
/// `acme.mascot`) and what it is allowed to do.
///
/// Types carry no commercial or vertical rules. A merchant's mascot is a
/// `jezaku.mascot` owned by a merchant; who may place it, and what an offer
/// means, belongs to the commerce domain (`docs/commerce-architecture.md`).
class SpatialObjectType {
  SpatialObjectType({
    required this.id,
    this.capabilities = const <SpatialCapability>{},
    this.intents = const <SpatialIntent>{},
    this.actionKinds = const <SpatialActionKind>{},
    this.customActionIds = const <String>{},
    this.isFallback = false,
  }) {
    if (!isValidId(id)) {
      throw ArgumentError.value(
        id,
        'id',
        'Must look like "publisher.name", lower case.',
      );
    }
  }

  /// Whether [id] is a publisher-qualified type id.
  static bool isValidId(String id) => id.length <= 64 && _typeId.hasMatch(id);

  final String id;
  final Set<SpatialCapability> capabilities;

  /// The intents this type reacts to.
  final Set<SpatialIntent> intents;

  /// The kinds of action a profile may bind for this type.
  final Set<SpatialActionKind> actionKinds;

  /// Ids of [SpatialActionKind.custom] actions this type declares.
  final Set<String> customActionIds;

  /// True for the safe stand-in used when a type id is not known.
  final bool isFallback;

  bool has(SpatialCapability capability) => capabilities.contains(capability);

  /// Whether this type may bind an action of [kind]: the type lists the kind
  /// and declares the capability the kind needs.
  bool allowsAction(SpatialActionKind kind) {
    if (!actionKinds.contains(kind)) {
      return false;
    }
    final needed = kind.requiredCapability;
    return needed == null || capabilities.contains(needed);
  }
}
