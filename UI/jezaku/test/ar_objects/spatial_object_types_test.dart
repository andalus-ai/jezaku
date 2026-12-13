import 'package:ar_engine/ar_engine.dart' show ARGestureType;
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_objects/models/interaction_profile.dart';
import 'package:jejaku/features/ar_objects/models/spatial_action.dart';
import 'package:jejaku/features/ar_objects/models/spatial_object_type.dart';
import 'package:jejaku/features/ar_objects/services/builtin_spatial_types.dart';
import 'package:jejaku/features/ar_objects/services/gesture_intents.dart';
import 'package:jejaku/features/ar_objects/services/spatial_object_type_registry.dart';

void main() {
  group('SpatialObjectType', () {
    test('accepts publisher-qualified ids and rejects the rest', () {
      for (final id in ['jezaku.frame', 'acme.store_mascot', 'a.b.c']) {
        expect(SpatialObjectType.isValidId(id), isTrue, reason: id);
      }
      for (final id in [
        '',
        'frame',
        'Jezaku.frame',
        'jezaku.',
        '.frame',
        'jezaku frame',
        '1jezaku.frame',
        'jezaku..frame',
        'a.${'b' * 70}',
      ]) {
        expect(SpatialObjectType.isValidId(id), isFalse, reason: id);
        expect(() => SpatialObjectType(id: id), throwsArgumentError,
            reason: id);
      }
    });

    test('an action is allowed only when listed and its capability is held',
        () {
      final listedButNoCapability = SpatialObjectType(
        id: 'test.broken',
        actionKinds: const {SpatialActionKind.playMedia},
      );
      final proper = SpatialObjectType(
        id: 'test.proper',
        capabilities: const {SpatialCapability.media},
        actionKinds: const {SpatialActionKind.playMedia},
      );

      expect(listedButNoCapability.allowsAction(SpatialActionKind.playMedia),
          isFalse);
      expect(proper.allowsAction(SpatialActionKind.playMedia), isTrue);
      expect(proper.allowsAction(SpatialActionKind.openDetails), isFalse,
          reason: 'not listed');
    });

    test('each action kind names the capability it needs', () {
      expect(SpatialActionKind.playMedia.requiredCapability,
          SpatialCapability.media);
      expect(SpatialActionKind.playAnimation.requiredCapability,
          SpatialCapability.animation);
      expect(SpatialActionKind.navigateTo.requiredCapability,
          SpatialCapability.navigationTarget);
      expect(SpatialActionKind.openDetails.requiredCapability, isNull);
    });
  });

  group('built-in types', () {
    final all = [frameType, modelType, mascotType, milestoneType, directionType];

    test('ids are valid and unique', () {
      expect(all.map((t) => t.id).toSet(), hasLength(all.length));
      expect(all.every((t) => SpatialObjectType.isValidId(t.id)), isTrue);
    });

    test('every type can react to interaction', () {
      for (final type in all) {
        expect(type.has(SpatialCapability.interaction), isTrue, reason: type.id);
        expect(type.actionKinds.every(type.allowsAction), isTrue,
            reason: '${type.id} lists an action it has no capability for');
      }
    });

    test('use cases map to the expected abilities', () {
      expect(frameType.allowsAction(SpatialActionKind.playMedia), isTrue);
      expect(mascotType.allowsAction(SpatialActionKind.playAnimation), isTrue);
      expect(mascotType.allowsAction(SpatialActionKind.openLink), isTrue);
      expect(milestoneType.allowsAction(SpatialActionKind.playAnimation),
          isTrue);
      expect(directionType.allowsAction(SpatialActionKind.navigateTo), isTrue);
      expect(frameType.allowsAction(SpatialActionKind.navigateTo), isFalse);
      expect(modelType.allowsAction(SpatialActionKind.openLink), isFalse,
          reason: 'only the mascot may link out');
    });

    test('fixed objects are not moved by gesture', () {
      expect(milestoneType.intents, isNot(contains(SpatialIntent.transform)));
      expect(directionType.intents, isNot(contains(SpatialIntent.transform)));
      expect(frameType.intents, contains(SpatialIntent.transform));
    });

    test('default profiles are valid for their own type', () {
      for (final type in [...all, unknownType]) {
        expect(defaultProfileFor(type).validateFor(type), isEmpty,
            reason: type.id);
      }
    });

    test('a tap does the natural thing on each type', () {
      SpatialAction tapOn(SpatialObjectType type) => defaultProfileFor(type)
          .bindingsFor(SpatialIntent.activate)
          .first
          .action;

      expect(tapOn(frameType), const PlayMediaAction());
      expect(tapOn(modelType), const PlayAnimationAction());
      expect(tapOn(mascotType), const PlayAnimationAction());
      expect(tapOn(milestoneType), const OpenDetailsAction());
      expect(tapOn(directionType), const OpenDetailsAction());
    });
  });

  group('SpatialObjectTypeRegistry', () {
    test('the built-in registry knows the shipped types', () {
      final registry = SpatialObjectTypeRegistry.builtIn();

      expect(registry.types, hasLength(5));
      expect(registry.resolve('jezaku.mascot'), same(mascotType));
      expect(registry.isKnown('jezaku.frame'), isTrue);
    });

    test('an unknown, malformed or missing id resolves to the safe fallback',
        () {
      final registry = SpatialObjectTypeRegistry.builtIn();

      for (final id in ['acme.hologram', 'nonsense', '', null]) {
        final type = registry.resolve(id);
        expect(type, same(unknownType), reason: '$id');
        expect(type.isFallback, isTrue);
      }
    });

    test('the fallback can be looked at but runs nothing', () {
      expect(unknownType.actionKinds, {SpatialActionKind.openDetails});
      expect(unknownType.intents, isNot(contains(SpatialIntent.activate)));
      expect(unknownType.intents, isNot(contains(SpatialIntent.transform)));
    });

    test('registering twice or registering the fallback is refused', () {
      final registry = SpatialObjectTypeRegistry.builtIn();

      expect(() => registry.register(frameType), throwsStateError);
      expect(() => registry.register(unknownType), throwsArgumentError);
    });

    test('a publisher type can be added and resolved', () {
      final mascot = SpatialObjectType(
        id: 'acme.store_mascot',
        capabilities: const {SpatialCapability.interaction},
        intents: const {SpatialIntent.activate},
      );
      final registry = SpatialObjectTypeRegistry(types: [mascot]);

      expect(registry.resolve('acme.store_mascot'), same(mascot));
    });

    test('the type list cannot be changed by callers', () {
      expect(
        () => SpatialObjectTypeRegistry.builtIn().types.add(frameType),
        throwsUnsupportedError,
      );
    });
  });

  group('spatialIntentFromGesture', () {
    test('maps every gesture', () {
      expect(spatialIntentFromGesture(ARGestureType.tap),
          SpatialIntent.activate);
      expect(spatialIntentFromGesture(ARGestureType.longPress),
          SpatialIntent.openDetails);
      expect(spatialIntentFromGesture(ARGestureType.doubleTap),
          SpatialIntent.select);
      for (final gesture in [
        ARGestureType.drag,
        ARGestureType.fling,
        ARGestureType.scale,
        ARGestureType.rotate,
      ]) {
        expect(spatialIntentFromGesture(gesture), SpatialIntent.transform,
            reason: '$gesture');
      }
      expect(
        ARGestureType.values.every(
          (g) => SpatialIntent.values.contains(spatialIntentFromGesture(g)),
        ),
        isTrue,
      );
    });
  });

  group('InteractionProfile.validateFor', () {
    test('flags intents, actions, custom ids, links and size', () {
      final profile = InteractionProfile([
        const ActionBinding(
          intent: SpatialIntent.transform,
          action: OpenDetailsAction(),
        ),
        ActionBinding(
          intent: SpatialIntent.activate,
          action: NavigateToAction('target-1'),
        ),
        const ActionBinding(
          intent: SpatialIntent.activate,
          action: CustomAction('acme.stamp'),
        ),
        ActionBinding(
          intent: SpatialIntent.activate,
          action: OpenLinkAction(Uri.parse('http://example.com')),
        ),
        for (var i = 0; i < InteractionProfile.maxBindings; i++)
          const ActionBinding(
            intent: SpatialIntent.activate,
            action: OpenDetailsAction(),
          ),
      ]);

      final issues = profile.validateFor(milestoneType);

      expect(
        issues,
        containsAll([
          InteractionProfileIssue.intentNotAllowed,
          InteractionProfileIssue.actionNotAllowed,
          InteractionProfileIssue.unknownCustomAction,
          InteractionProfileIssue.unsafeLink,
          InteractionProfileIssue.tooManyBindings,
        ]),
      );
    });

    test('an empty profile is valid', () {
      expect(InteractionProfile.empty.validateFor(frameType), isEmpty);
    });
  });

  group('SpatialAction', () {
    test('equal actions are equal', () {
      expect(const PlayAnimationAction(clip: 'Wave', loop: true),
          const PlayAnimationAction(clip: 'Wave', loop: true));
      expect(const PlayAnimationAction(clip: 'Wave'),
          isNot(const PlayAnimationAction(clip: 'Jump')));
      expect(const CustomAction('a.b', payload: {'x': 1}),
          const CustomAction('a.b', payload: {'x': 1}));
      expect(const CustomAction('a.b', payload: {'x': 1}),
          isNot(const CustomAction('a.b', payload: {'x': 2})));
      expect(NavigateToAction('t1'), NavigateToAction('t1'));
    });

    test('only plain https links are safe', () {
      expect(OpenLinkAction(Uri.parse('https://example.com/a')).isSafe, isTrue);
      for (final bad in [
        'http://example.com',
        'javascript:alert(1)',
        'intent://x#Intent;end',
        'https://user:pw@example.com',
        'https:///nohost',
        'file:///etc/passwd',
      ]) {
        expect(OpenLinkAction(Uri.parse(bad)).isSafe, isFalse, reason: bad);
      }
    });

    test('a navigation target must not be blank', () {
      expect(() => NavigateToAction('  '), throwsArgumentError);
    });
  });
}
