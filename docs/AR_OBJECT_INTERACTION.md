# AR objects and interaction (client foundation)

> Status: the pure-Dart model and rules described here exist in `UI/jezaku/lib/features/ar_objects/` with unit tests. Nothing in the AR viewer uses them yet (see "Not done"). It follows `docs/spatial-core.md` ("Spatial Object", "Type registry", "Interactions"); it does not add backend contracts.

## Why

A frame is one kind of AR object. The product also needs a mascot that waves and points to an offer, a milestone along a trail, a direction arrow, and later more. Each should react to a tap or gesture, play motion or video, and open details, without the viewer growing a special case per object.

## Model

- **`SpatialObjectType`**: a publisher-qualified id (`jezaku.frame`, `acme.store_mascot`), the capabilities it has (`media`, `animation`, `interaction`, `navigationTarget`), the intents it reacts to, and the kinds of action a profile may bind.
- **Built-in types**: `jezaku.frame`, `jezaku.model`, `jezaku.mascot`, `jezaku.milestone`, `jezaku.direction`. Types hold no commercial rules: a merchant's mascot is a `jezaku.mascot` owned by a merchant; who may place it and what an offer means stays in the commerce domain (`docs/commerce-architecture.md`).
- **Unknown types fail closed**: an id the app does not know resolves to `jezaku.unknown`, which can be looked at and dismissed and runs nothing.
- **`SpatialIntent`**: what the person means (`activate`, `select`, `deselect`, `openDetails`, `focus`, `dismiss`, `transform`). Gestures map to intents (`tap` activates, `longPress` opens details, `doubleTap` selects, drag/fling/pinch/twist transform). A screen reader or switch produces the same intents.
- **`SpatialAction`** (a description, never code): `PlayMediaAction`, `PlayAnimationAction`, `OpenDetailsAction`, `OpenLinkAction`, `NavigateToAction`, `CustomAction` (only ids the type declares).
- **`InteractionProfile`**: ordered intent-to-action bindings (max 12). For one intent the first allowed binding wins, so an object can list a preferred action and a fallback. `validateFor(type)` reports what is wrong.
- **`SpatialInteractionDispatcher`** decides one event:
  1. not visible: denied (visibility stays decided by `ar_viewer/visibility/`; the dispatcher only receives the result);
  2. `transform`: only the owner while editing, never for fixed types (milestone, direction); no action, the editor applies it;
  3. repeats of the same intent on the same object within 500 ms are ignored;
  4. actions the type does not allow, undeclared custom actions and unsafe links never run;
  5. links need the host's permission and always `requiresConfirmation`; only plain https.
  `accessibleBindings` lists what can be done without a gesture, for screen-reader actions and a visible menu.

## How playback fits

`PlayMediaAction` is carried out by the host with `VideoPlaybackController`, after `decidePlayback` (S1) and the decoder budget agree. `PlayAnimationAction` is carried out by an idle-preset or clip controller (S6-S10); a type or renderer without `animation` support simply does not offer it. Autoplay stays opt-in (decision 4 in `docs/AR_ANIMATION_AND_VIDEO_PLAYBACK.md`); a tap is always an explicit play.

## Not done

- **Frames only so far (S5b)**: `ARAnchorBubble` uses the dispatcher for frames: an unfocused card still focuses on tap; a focused card with a local recording plays/pauses it inside the card (`frame_card_playback.dart`), with a screen-reader action. Mascots, milestones, direction arrows and models have no viewer wiring yet, and hit selection from the 3D scene (`ARGestureEvent.entityId` to an object id) is not connected.
- Object-type data from the backend (`type`, `interactionProfile` fields), type registry from extension manifests, schema versions.
- Navigation target hand-off (`NavigateToAction`) to the route planner.
- Localised labels for accessible actions.
- Custom actions have no executor: a type that declares one needs a host handler.
- Nothing here has run on a device.
