import 'package:jejaku/features/ar_objects/models/spatial_action.dart';
import 'package:jejaku/features/ar_objects/models/spatial_object_type.dart';

/// "When this intent happens, do this action."
class ActionBinding {
  const ActionBinding({required this.intent, required this.action});

  final SpatialIntent intent;
  final SpatialAction action;
}

enum InteractionProfileIssue {
  /// The type does not react to this intent.
  intentNotAllowed,

  /// The type does not allow this kind of action, or lacks its capability.
  actionNotAllowed,

  /// A custom action the type does not declare.
  unknownCustomAction,

  /// A link that is not plain https.
  unsafeLink,

  /// More bindings than a profile may have.
  tooManyBindings,
}

/// The ordered intent-to-action bindings of one object. For one intent the
/// first binding that is allowed wins, so an object can list a preferred
/// action and a fallback.
class InteractionProfile {
  const InteractionProfile(this.bindings);

  static const InteractionProfile empty = InteractionProfile(<ActionBinding>[]);

  /// Upper bound, so a hostile or broken definition stays small.
  static const int maxBindings = 12;

  final List<ActionBinding> bindings;

  Iterable<ActionBinding> bindingsFor(SpatialIntent intent) =>
      bindings.where((binding) => binding.intent == intent);

  /// Everything wrong with this profile for [type]. Empty means it is valid.
  List<InteractionProfileIssue> validateFor(SpatialObjectType type) {
    final issues = <InteractionProfileIssue>{};
    if (bindings.length > maxBindings) {
      issues.add(InteractionProfileIssue.tooManyBindings);
    }
    for (final binding in bindings) {
      if (!type.intents.contains(binding.intent)) {
        issues.add(InteractionProfileIssue.intentNotAllowed);
      }
      final action = binding.action;
      if (!type.allowsAction(action.kind)) {
        issues.add(InteractionProfileIssue.actionNotAllowed);
      }
      if (action is CustomAction &&
          !type.customActionIds.contains(action.id)) {
        issues.add(InteractionProfileIssue.unknownCustomAction);
      }
      if (action is OpenLinkAction && !action.isSafe) {
        issues.add(InteractionProfileIssue.unsafeLink);
      }
    }
    return List<InteractionProfileIssue>.unmodifiable(issues);
  }
}
