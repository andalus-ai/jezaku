import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_objects/models/interaction_profile.dart';
import 'package:jejaku/features/ar_objects/models/spatial_action.dart';
import 'package:jejaku/features/ar_objects/models/spatial_object_type.dart';
import 'package:jejaku/features/ar_objects/services/builtin_spatial_types.dart';
import 'package:jejaku/features/ar_objects/services/spatial_interaction_dispatcher.dart';

const _visible = InteractionContext(isVisible: true);

class _Clock {
  DateTime now = DateTime.utc(2026, 12, 14, 8);

  void advance(Duration by) => now = now.add(by);
}

SpatialInteractionEvent _event(SpatialIntent intent, [String id = 'obj-1']) =>
    SpatialInteractionEvent(objectId: id, intent: intent);

SpatialInteractionDispatcher _dispatcher(
  SpatialObjectType type, {
  InteractionProfile? profile,
  _Clock? clock,
}) {
  return SpatialInteractionDispatcher(
    type: type,
    profile: profile ?? defaultProfileFor(type),
    now: clock == null ? null : () => clock.now,
  );
}

void main() {
  group('what a tap does', () {
    test('a frame plays its media', () {
      final outcome = _dispatcher(frameType)
          .dispatch(_event(SpatialIntent.activate), _visible);

      expect(outcome.status, InteractionStatus.handled);
      expect(outcome.action, const PlayMediaAction());
      expect(outcome.requiresConfirmation, isFalse);
    });

    test('a mascot plays an animation, a milestone opens its details', () {
      expect(
        _dispatcher(mascotType)
            .dispatch(_event(SpatialIntent.activate), _visible)
            .action,
        const PlayAnimationAction(),
      );
      expect(
        _dispatcher(milestoneType)
            .dispatch(_event(SpatialIntent.activate), _visible)
            .action,
        const OpenDetailsAction(),
      );
    });

    test('a direction arrow can navigate to its target', () {
      final target = NavigateToAction('stop-3');
      final dispatcher = _dispatcher(
        directionType,
        profile: InteractionProfile([
          ActionBinding(intent: SpatialIntent.activate, action: target),
        ]),
      );

      final outcome =
          dispatcher.dispatch(_event(SpatialIntent.activate), _visible);

      expect(outcome.action, target);
    });

    test('a specific clip or media item is passed through', () {
      final dispatcher = _dispatcher(
        mascotType,
        profile: const InteractionProfile([
          ActionBinding(
            intent: SpatialIntent.activate,
            action: PlayAnimationAction(clip: 'Wave', loop: false),
          ),
          ActionBinding(
            intent: SpatialIntent.openDetails,
            action: PlayMediaAction(mediaId: 'promo-1'),
          ),
        ]),
      );

      expect(
        dispatcher.dispatch(_event(SpatialIntent.activate), _visible).action,
        const PlayAnimationAction(clip: 'Wave'),
      );
      expect(
        dispatcher
            .dispatch(_event(SpatialIntent.openDetails), _visible)
            .action,
        const PlayMediaAction(mediaId: 'promo-1'),
      );
    });
  });

  group('visibility', () {
    test('an object that is not visible cannot be interacted with', () {
      final outcome = _dispatcher(frameType).dispatch(
        _event(SpatialIntent.activate),
        const InteractionContext(isVisible: false),
      );

      expect(outcome.status, InteractionStatus.denied);
      expect(outcome.reason, InteractionReason.notVisible);
      expect(outcome.action, isNull);
    });

    test('being the owner does not override visibility', () {
      final outcome = _dispatcher(frameType).dispatch(
        _event(SpatialIntent.activate),
        const InteractionContext(isVisible: false, isOwner: true),
      );

      expect(outcome.reason, InteractionReason.notVisible);
    });
  });

  group('intents and bindings', () {
    test('an intent the type does not react to is ignored quietly', () {
      final outcome = _dispatcher(unknownType)
          .dispatch(_event(SpatialIntent.activate), _visible);

      expect(outcome.status, InteractionStatus.ignored);
      expect(outcome.reason, InteractionReason.noBinding);
    });

    test('an intent with no binding is ignored', () {
      final outcome = _dispatcher(frameType, profile: InteractionProfile.empty)
          .dispatch(_event(SpatialIntent.activate), _visible);

      expect(outcome.status, InteractionStatus.ignored);
      expect(outcome.reason, InteractionReason.noBinding);
    });

    test('the first allowed binding wins; a disallowed one is skipped', () {
      final dispatcher = _dispatcher(
        frameType,
        profile: InteractionProfile([
          ActionBinding(
            intent: SpatialIntent.activate,
            action: NavigateToAction('x'), // a frame cannot navigate
          ),
          const ActionBinding(
            intent: SpatialIntent.activate,
            action: PlayMediaAction(),
          ),
        ]),
      );

      expect(
        dispatcher.dispatch(_event(SpatialIntent.activate), _visible).action,
        const PlayMediaAction(),
      );
    });

    test('only disallowed bindings means denied, not run', () {
      final dispatcher = _dispatcher(
        frameType,
        profile: InteractionProfile([
          ActionBinding(
            intent: SpatialIntent.activate,
            action: NavigateToAction('x'),
          ),
        ]),
      );

      final outcome =
          dispatcher.dispatch(_event(SpatialIntent.activate), _visible);

      expect(outcome.status, InteractionStatus.denied);
      expect(outcome.reason, InteractionReason.notAllowedForType);
      expect(outcome.action, isNull);
    });

    test('an animation action on a type without animation never runs', () {
      final dispatcher = _dispatcher(
        frameType,
        profile: const InteractionProfile([
          ActionBinding(
            intent: SpatialIntent.activate,
            action: PlayAnimationAction(),
          ),
        ]),
      );

      expect(
        dispatcher.dispatch(_event(SpatialIntent.activate), _visible).status,
        InteractionStatus.denied,
      );
    });
  });

  group('custom actions', () {
    final stampType = SpatialObjectType(
      id: 'acme.stamp_post',
      capabilities: const {SpatialCapability.interaction},
      intents: const {SpatialIntent.activate},
      actionKinds: const {SpatialActionKind.custom},
      customActionIds: const {'acme.collect_stamp'},
    );

    test('a declared custom action is handed to the host', () {
      final dispatcher = _dispatcher(
        stampType,
        profile: const InteractionProfile([
          ActionBinding(
            intent: SpatialIntent.activate,
            action: CustomAction('acme.collect_stamp'),
          ),
        ]),
      );

      expect(
        dispatcher.dispatch(_event(SpatialIntent.activate), _visible).action,
        const CustomAction('acme.collect_stamp'),
      );
    });

    test('an undeclared custom action fails closed', () {
      final dispatcher = _dispatcher(
        stampType,
        profile: const InteractionProfile([
          ActionBinding(
            intent: SpatialIntent.activate,
            action: CustomAction('acme.steal_data'),
          ),
        ]),
      );

      final outcome =
          dispatcher.dispatch(_event(SpatialIntent.activate), _visible);

      expect(outcome.status, InteractionStatus.denied);
      expect(outcome.reason, InteractionReason.unknownCustomAction);
    });
  });

  group('links', () {
    InteractionProfile linkProfile(String url) => InteractionProfile([
          ActionBinding(
            intent: SpatialIntent.activate,
            action: OpenLinkAction(Uri.parse(url)),
          ),
        ]);

    test('a safe link needs the host to allow it and always asks first', () {
      final dispatcher =
          _dispatcher(mascotType, profile: linkProfile('https://shop.example'));

      final outcome = dispatcher.dispatch(
        _event(SpatialIntent.activate),
        const InteractionContext(isVisible: true, externalLinksAllowed: true),
      );

      expect(outcome.status, InteractionStatus.handled);
      expect(outcome.requiresConfirmation, isTrue);
      expect((outcome.action! as OpenLinkAction).uri.host, 'shop.example');
    });

    test('links are blocked when the host does not allow them', () {
      final dispatcher =
          _dispatcher(mascotType, profile: linkProfile('https://shop.example'));

      final outcome =
          dispatcher.dispatch(_event(SpatialIntent.activate), _visible);

      expect(outcome.status, InteractionStatus.denied);
      expect(outcome.reason, InteractionReason.linkBlocked);
    });

    test('an unsafe link is blocked even when links are allowed', () {
      for (final url in ['http://shop.example', 'javascript:alert(1)']) {
        final dispatcher = _dispatcher(mascotType, profile: linkProfile(url));

        final outcome = dispatcher.dispatch(
          _event(SpatialIntent.activate),
          const InteractionContext(isVisible: true, externalLinksAllowed: true),
        );

        expect(outcome.reason, InteractionReason.linkBlocked, reason: url);
      }
    });

    test('a type that may not link out never links', () {
      final dispatcher =
          _dispatcher(modelType, profile: linkProfile('https://shop.example'));

      final outcome = dispatcher.dispatch(
        _event(SpatialIntent.activate),
        const InteractionContext(isVisible: true, externalLinksAllowed: true),
      );

      expect(outcome.reason, InteractionReason.notAllowedForType);
    });
  });

  group('transform', () {
    test('only the owner, while editing, may move an object', () {
      final dispatcher = _dispatcher(frameType);
      final event = _event(SpatialIntent.transform);

      final viewer = dispatcher.dispatch(event, _visible);
      final ownerNotEditing = dispatcher.dispatch(
        event,
        const InteractionContext(isVisible: true, isOwner: true),
      );
      final editingNotOwner = dispatcher.dispatch(
        event,
        const InteractionContext(isVisible: true, isEditing: true),
      );
      final ownerEditing = dispatcher.dispatch(
        event,
        const InteractionContext(
          isVisible: true,
          isOwner: true,
          isEditing: true,
        ),
      );

      for (final outcome in [viewer, ownerNotEditing, editingNotOwner]) {
        expect(outcome.status, InteractionStatus.ignored);
        expect(outcome.reason, InteractionReason.notEditable);
      }
      expect(ownerEditing.status, InteractionStatus.handled);
      expect(ownerEditing.action, isNull,
          reason: 'the editor applies the gesture itself');
    });

    test('fixed objects cannot be moved even by their owner', () {
      final outcome = _dispatcher(milestoneType).dispatch(
        _event(SpatialIntent.transform),
        const InteractionContext(
          isVisible: true,
          isOwner: true,
          isEditing: true,
        ),
      );

      expect(outcome.status, InteractionStatus.ignored);
    });

    test('a stream of drag events is never treated as repeats', () {
      final clock = _Clock();
      final dispatcher = _dispatcher(frameType, clock: clock);
      const editing = InteractionContext(
        isVisible: true,
        isOwner: true,
        isEditing: true,
      );

      for (var i = 0; i < 5; i++) {
        expect(
          dispatcher.dispatch(_event(SpatialIntent.transform), editing).status,
          InteractionStatus.handled,
        );
      }
    });
  });

  group('repeats', () {
    test('the same intent on the same object within the window is dropped',
        () {
      final clock = _Clock();
      final dispatcher = _dispatcher(frameType, clock: clock);

      final first =
          dispatcher.dispatch(_event(SpatialIntent.activate), _visible);
      clock.advance(const Duration(milliseconds: 200));
      final repeat =
          dispatcher.dispatch(_event(SpatialIntent.activate), _visible);

      expect(first.status, InteractionStatus.handled);
      expect(repeat.status, InteractionStatus.ignored);
      expect(repeat.reason, InteractionReason.duplicate);
    });

    test('after the window the same tap counts again', () {
      final clock = _Clock();
      final dispatcher = _dispatcher(frameType, clock: clock);

      dispatcher.dispatch(_event(SpatialIntent.activate), _visible);
      clock.advance(const Duration(milliseconds: 600));

      expect(
        dispatcher.dispatch(_event(SpatialIntent.activate), _visible).status,
        InteractionStatus.handled,
      );
    });

    test('a different object or a different intent is not a repeat', () {
      final clock = _Clock();
      final dispatcher = _dispatcher(frameType, clock: clock);

      dispatcher.dispatch(_event(SpatialIntent.activate, 'a'), _visible);

      expect(
        dispatcher
            .dispatch(_event(SpatialIntent.activate, 'b'), _visible)
            .status,
        InteractionStatus.handled,
      );
      expect(
        dispatcher
            .dispatch(_event(SpatialIntent.openDetails, 'a'), _visible)
            .status,
        InteractionStatus.handled,
      );
    });

    test('a refused interaction does not start a repeat window', () {
      final clock = _Clock();
      final dispatcher = _dispatcher(frameType, clock: clock);

      dispatcher.dispatch(
        _event(SpatialIntent.activate),
        const InteractionContext(isVisible: false),
      );

      expect(
        dispatcher.dispatch(_event(SpatialIntent.activate), _visible).status,
        InteractionStatus.handled,
      );
    });
  });

  group('accessibleBindings', () {
    test('lists what a person can do without gestures, once per intent', () {
      final bindings = _dispatcher(frameType).accessibleBindings(_visible);

      expect(
        bindings.map((b) => b.intent).toList(),
        [SpatialIntent.activate, SpatialIntent.openDetails],
      );
      expect(bindings.first.action, const PlayMediaAction());
    });

    test('is empty for an object that is not visible', () {
      expect(
        _dispatcher(frameType)
            .accessibleBindings(const InteractionContext(isVisible: false)),
        isEmpty,
      );
    });

    test('leaves out links the host does not allow, and never lists transform',
        () {
      final dispatcher = _dispatcher(
        mascotType,
        profile: InteractionProfile([
          ActionBinding(
            intent: SpatialIntent.activate,
            action: OpenLinkAction(Uri.parse('https://shop.example')),
          ),
          const ActionBinding(
            intent: SpatialIntent.transform,
            action: OpenDetailsAction(),
          ),
        ]),
      );

      expect(dispatcher.accessibleBindings(_visible), isEmpty);
      expect(
        dispatcher
            .accessibleBindings(const InteractionContext(
              isVisible: true,
              externalLinksAllowed: true,
            ))
            .map((b) => b.intent),
        [SpatialIntent.activate],
      );
    });

    test('does not use up the repeat window', () {
      final clock = _Clock();
      final dispatcher = _dispatcher(frameType, clock: clock);

      dispatcher.accessibleBindings(_visible);

      expect(
        dispatcher.dispatch(_event(SpatialIntent.activate), _visible).status,
        InteractionStatus.handled,
      );
    });
  });
}
