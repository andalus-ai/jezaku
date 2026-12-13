import 'package:jejaku/features/ar_objects/models/interaction_profile.dart';
import 'package:jejaku/features/ar_objects/models/spatial_action.dart';
import 'package:jejaku/features/ar_objects/models/spatial_object_type.dart';

const _allIntents = <SpatialIntent>{
  SpatialIntent.activate,
  SpatialIntent.select,
  SpatialIntent.deselect,
  SpatialIntent.openDetails,
  SpatialIntent.focus,
  SpatialIntent.dismiss,
  SpatialIntent.transform,
};

/// Intents for objects the owner does not drag around (a milestone is fixed
/// to its place, an arrow points where the route says).
const _fixedIntents = <SpatialIntent>{
  SpatialIntent.activate,
  SpatialIntent.select,
  SpatialIntent.deselect,
  SpatialIntent.openDetails,
  SpatialIntent.focus,
  SpatialIntent.dismiss,
};

/// A hung frame: a photo or recording card.
final SpatialObjectType frameType = SpatialObjectType(
  id: 'jezaku.frame',
  capabilities: const {SpatialCapability.media, SpatialCapability.interaction},
  intents: _allIntents,
  actionKinds: const {
    SpatialActionKind.playMedia,
    SpatialActionKind.openDetails,
  },
);

/// Any 3D model that is not one of the more specific types below.
final SpatialObjectType modelType = SpatialObjectType(
  id: 'jezaku.model',
  capabilities: const {
    SpatialCapability.animation,
    SpatialCapability.interaction,
  },
  intents: _allIntents,
  actionKinds: const {
    SpatialActionKind.playAnimation,
    SpatialActionKind.openDetails,
  },
);

/// A character that waves, talks or points: a place's mascot, a guide, a
/// merchant's brand character. Commerce rules live in the commerce domain.
final SpatialObjectType mascotType = SpatialObjectType(
  id: 'jezaku.mascot',
  capabilities: const {
    SpatialCapability.animation,
    SpatialCapability.media,
    SpatialCapability.interaction,
  },
  intents: _allIntents,
  actionKinds: const {
    SpatialActionKind.playAnimation,
    SpatialActionKind.playMedia,
    SpatialActionKind.openDetails,
    SpatialActionKind.openLink,
  },
);

/// A marker for a point in a journey: a stop, a checkpoint, a trail step.
final SpatialObjectType milestoneType = SpatialObjectType(
  id: 'jezaku.milestone',
  capabilities: const {
    SpatialCapability.animation,
    SpatialCapability.interaction,
  },
  intents: _fixedIntents,
  actionKinds: const {
    SpatialActionKind.playAnimation,
    SpatialActionKind.openDetails,
  },
);

/// An arrow or marker that guides someone toward a target.
final SpatialObjectType directionType = SpatialObjectType(
  id: 'jezaku.direction',
  capabilities: const {
    SpatialCapability.navigationTarget,
    SpatialCapability.interaction,
  },
  intents: _fixedIntents,
  actionKinds: const {
    SpatialActionKind.navigateTo,
    SpatialActionKind.openDetails,
  },
);

/// Stand-in for a type id this app does not know. It can be looked at and
/// dismissed, nothing else, so a newer object type never runs unknown
/// behaviour on an older app.
final SpatialObjectType unknownType = SpatialObjectType(
  id: 'jezaku.unknown',
  capabilities: const {SpatialCapability.interaction},
  intents: const {
    SpatialIntent.select,
    SpatialIntent.deselect,
    SpatialIntent.openDetails,
    SpatialIntent.focus,
    SpatialIntent.dismiss,
  },
  actionKinds: const {SpatialActionKind.openDetails},
  isFallback: true,
);

/// What a tap does on each built-in type when the object defines nothing of
/// its own.
InteractionProfile defaultProfileFor(SpatialObjectType type) {
  switch (type.id) {
    case 'jezaku.frame':
      return const InteractionProfile([
        ActionBinding(
          intent: SpatialIntent.activate,
          action: PlayMediaAction(),
        ),
        ActionBinding(
          intent: SpatialIntent.openDetails,
          action: OpenDetailsAction(),
        ),
      ]);
    case 'jezaku.model' || 'jezaku.mascot':
      return const InteractionProfile([
        ActionBinding(
          intent: SpatialIntent.activate,
          action: PlayAnimationAction(),
        ),
        ActionBinding(
          intent: SpatialIntent.openDetails,
          action: OpenDetailsAction(),
        ),
      ]);
    case 'jezaku.unknown':
      return const InteractionProfile([
        ActionBinding(
          intent: SpatialIntent.openDetails,
          action: OpenDetailsAction(),
        ),
      ]);
    default:
      // Milestones and arrows open their details; an arrow's
      // navigation target is set by the route, not by a default.
      return const InteractionProfile([
        ActionBinding(
          intent: SpatialIntent.activate,
          action: OpenDetailsAction(),
        ),
        ActionBinding(
          intent: SpatialIntent.openDetails,
          action: OpenDetailsAction(),
        ),
      ]);
  }
}
