import 'package:jejaku/features/ar_objects/models/interaction_profile.dart';
import 'package:jejaku/features/ar_objects/models/spatial_action.dart';
import 'package:jejaku/features/ar_objects/models/spatial_object_type.dart';

/// One thing a person did to an object, already reduced to an intent.
class SpatialInteractionEvent {
  const SpatialInteractionEvent({
    required this.objectId,
    required this.intent,
  });

  final String objectId;
  final SpatialIntent intent;
}

/// What the host knows right now that decides whether an interaction counts.
class InteractionContext {
  const InteractionContext({
    required this.isVisible,
    this.isOwner = false,
    this.isEditing = false,
    this.externalLinksAllowed = false,
  });

  /// The object passes the frame/object visibility rules and is on screen.
  /// Visibility itself is decided elsewhere; this only carries the result.
  final bool isVisible;
  final bool isOwner;

  /// The owner is in an edit mode where moving objects is allowed.
  final bool isEditing;

  /// The host may offer to open web links (not offline, not a child account
  /// without parental approval, and so on).
  final bool externalLinksAllowed;
}

enum InteractionStatus {
  /// Do [InteractionOutcome.action], or let the editor apply a transform
  /// when there is no action.
  handled,

  /// Nothing to do, and nothing to tell the person.
  ignored,

  /// Refused; the host may explain with [InteractionOutcome.reason].
  denied,
}

enum InteractionReason {
  notVisible,
  noBinding,
  notEditable,
  duplicate,
  notAllowedForType,
  linkBlocked,
  unknownCustomAction,
}

class InteractionOutcome {
  const InteractionOutcome._(
    this.status, {
    this.action,
    this.reason,
    this.requiresConfirmation = false,
  });

  const InteractionOutcome.handled(
    SpatialAction action, {
    bool requiresConfirmation = false,
  }) : this._(
          InteractionStatus.handled,
          action: action,
          requiresConfirmation: requiresConfirmation,
        );

  /// The owner may move, scale or rotate the object. Carries no action: the
  /// editor applies the gesture itself.
  const InteractionOutcome.transformAllowed()
      : this._(InteractionStatus.handled);

  const InteractionOutcome.ignored(InteractionReason reason)
      : this._(InteractionStatus.ignored, reason: reason);

  const InteractionOutcome.denied(InteractionReason reason)
      : this._(InteractionStatus.denied, reason: reason);

  final InteractionStatus status;
  final SpatialAction? action;
  final InteractionReason? reason;

  /// The host must ask the person before carrying out [action] (links).
  final bool requiresConfirmation;

  bool get isHandled => status == InteractionStatus.handled;
}

/// Decides what an interaction on one object does. Pure apart from the clock
/// it uses to drop accidental repeats.
///
/// Rules, in order:
/// 1. An object that is not visible cannot be interacted with.
/// 2. `transform` is only for the owner while editing.
/// 3. The same intent on the same object within [debounce] is a repeat and
///    is ignored (double-fired taps, a screen reader and a tap together).
/// 4. The first binding for the intent that the type allows wins. Actions the
///    type does not allow, unknown custom actions and unsafe links never run.
/// 5. Links always ask for confirmation, and only when the host allows them.
class SpatialInteractionDispatcher {
  SpatialInteractionDispatcher({
    required this.type,
    required this.profile,
    DateTime Function()? now,
    this.debounce = const Duration(milliseconds: 500),
  }) : _now = now ?? DateTime.now;

  final SpatialObjectType type;
  final InteractionProfile profile;
  final Duration debounce;
  final DateTime Function() _now;

  final Map<String, DateTime> _lastHandled = <String, DateTime>{};

  /// Decides [event] and remembers it for repeat detection.
  InteractionOutcome dispatch(
    SpatialInteractionEvent event,
    InteractionContext context,
  ) {
    final outcome = _resolve(event.intent, context);
    if (outcome.status == InteractionStatus.handled &&
        event.intent != SpatialIntent.transform) {
      final key = '${event.objectId}|${event.intent.name}';
      final now = _now();
      final last = _lastHandled[key];
      if (last != null && now.difference(last) < debounce) {
        return const InteractionOutcome.ignored(InteractionReason.duplicate);
      }
      _lastHandled[key] = now;
      _forgetOld(now);
    }
    return outcome;
  }

  /// Bindings a person can reach without any gesture, for screen-reader
  /// actions and a visible menu. Same rules as [dispatch], but nothing is
  /// remembered and `transform` is never listed.
  List<ActionBinding> accessibleBindings(InteractionContext context) {
    final result = <ActionBinding>[];
    for (final intent in SpatialIntent.values) {
      if (intent == SpatialIntent.transform) {
        continue;
      }
      for (final binding in profile.bindingsFor(intent)) {
        if (_check(binding, context) == null) {
          result.add(binding);
          break;
        }
      }
    }
    return List<ActionBinding>.unmodifiable(result);
  }

  InteractionOutcome _resolve(SpatialIntent intent, InteractionContext context) {
    if (!context.isVisible) {
      return const InteractionOutcome.denied(InteractionReason.notVisible);
    }
    if (!type.intents.contains(intent)) {
      return const InteractionOutcome.ignored(InteractionReason.noBinding);
    }
    if (intent == SpatialIntent.transform &&
        !(context.isOwner && context.isEditing)) {
      return const InteractionOutcome.ignored(InteractionReason.notEditable);
    }
    if (intent == SpatialIntent.transform) {
      // The editor moves the object itself; there is no action to run.
      return const InteractionOutcome.transformAllowed();
    }

    InteractionReason? firstRefusal;
    var hadBinding = false;
    for (final binding in profile.bindingsFor(intent)) {
      hadBinding = true;
      final refusal = _check(binding, context);
      if (refusal == null) {
        return InteractionOutcome.handled(
          binding.action,
          requiresConfirmation: binding.action is OpenLinkAction,
        );
      }
      firstRefusal ??= refusal;
    }
    if (!hadBinding) {
      return const InteractionOutcome.ignored(InteractionReason.noBinding);
    }
    return InteractionOutcome.denied(firstRefusal!);
  }

  /// Why [binding] may not run, or null when it may.
  InteractionReason? _check(ActionBinding binding, InteractionContext context) {
    if (!context.isVisible) {
      return InteractionReason.notVisible;
    }
    if (!type.intents.contains(binding.intent)) {
      return InteractionReason.notAllowedForType;
    }
    final action = binding.action;
    if (!type.allowsAction(action.kind)) {
      return InteractionReason.notAllowedForType;
    }
    if (action is CustomAction && !type.customActionIds.contains(action.id)) {
      return InteractionReason.unknownCustomAction;
    }
    if (action is OpenLinkAction &&
        (!action.isSafe || !context.externalLinksAllowed)) {
      return InteractionReason.linkBlocked;
    }
    return null;
  }

  void _forgetOld(DateTime now) {
    _lastHandled.removeWhere((_, at) => now.difference(at) >= debounce);
  }
}
