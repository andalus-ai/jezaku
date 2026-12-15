import 'dart:async';

import 'package:ar_engine/ar_engine.dart';

/// Checks an [ARModelAnimationController] implementation against the rules
/// documented on the interface, and returns every rule it breaks (empty when
/// it conforms).
///
/// A list of messages rather than `expect` calls keeps this usable from any
/// test runner, and a failing run says exactly which rule broke:
///
/// ```dart
/// expect(
///   await verifyModelAnimationControllerContract(
///     create: MyController.new,
///     elapse: (controller, time) => ...,
///   ),
///   isEmpty,
/// );
/// ```
///
/// [create] builds a fresh controller for the given clips. [elapse] moves
/// time forward by the given amount: a fake advances its clock, a real
/// controller waits. [positionToleranceSeconds] allows for the jitter of a
/// real clock; a fake can use a tiny value.
Future<List<String>> verifyModelAnimationControllerContract({
  required ARModelAnimationController Function(
    List<ARModelAnimationClip> clips,
  ) create,
  required Future<void> Function(
    ARModelAnimationController controller,
    Duration elapsed,
  ) elapse,
  double positionToleranceSeconds = 0.05,
}) async {
  final violations = <String>[];
  const clips = <ARModelAnimationClip>[
    ARModelAnimationClip(index: 0, name: 'walk', durationSeconds: 2, channelCount: 4),
    ARModelAnimationClip(index: 1, name: 'pose', durationSeconds: 0, channelCount: 1),
  ];
  const walk = 0;
  const pose = 1;

  Future<void> scenario(
    String name,
    Future<void> Function(
      ARModelAnimationController c,
      void Function(bool ok, String rule) check,
    ) body,
  ) async {
    final controller = create(clips);
    void check(bool ok, String rule) {
      if (!ok) violations.add('$name: $rule');
    }

    try {
      await body(controller, check);
    } catch (error) {
      violations.add('$name: threw unexpectedly: $error');
    } finally {
      try {
        await controller.dispose();
      } catch (error) {
        violations.add('$name: dispose threw: $error');
      }
    }
  }

  bool near(double a, double b) => (a - b).abs() <= positionToleranceSeconds;

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  await scenario('initial state', (c, check) async {
    check(c.state == const ARModelAnimationState.idle(), 'starts idle');
    check(c.clips.length == clips.length, 'exposes the model clips');
    check(!c.state.hasClip, 'idle has no clip selected');
  });

  await scenario('play', (c, check) async {
    final seen = <ARModelAnimationState>[];
    final sub = c.stateStream.listen(seen.add);
    await c.play(clips[walk]);
    await settle();
    await sub.cancel();
    check(c.state.phase == ARModelAnimationPhase.playing, 'play starts playing');
    check(c.state.clipIndex == walk, 'play selects the clip');
    check(near(c.state.positionSeconds, 0), 'play starts at 0');
    check(c.state.durationSeconds == 2, 'state carries the clip duration');
    check(!c.state.loop && c.state.speed == 1, 'defaults are no loop, speed 1');
    check(
      seen.any((s) => s.phase == ARModelAnimationPhase.playing),
      'stateStream announces playing',
    );
  });

  await scenario('unknown clip', (c, check) async {
    Object? error;
    try {
      await c.play(
        const ARModelAnimationClip(
          index: 99,
          durationSeconds: 1,
          channelCount: 1,
        ),
      );
    } catch (e) {
      error = e;
    }
    check(error is ArgumentError, 'a clip of another model throws ArgumentError');
    check(c.state.phase == ARModelAnimationPhase.idle, 'and nothing starts');
  });

  await scenario('speed limits', (c, check) async {
    await c.play(clips[walk], speed: 100);
    check(c.state.speed == maxModelAnimationSpeed, 'speed is capped');
    await c.play(clips[walk], speed: 0);
    check(c.state.speed == minModelAnimationSpeed, 'speed has a floor');
    await c.play(clips[walk], speed: double.nan);
    check(c.state.speed == 1, 'NaN speed means normal speed');
  });

  await scenario('time and speed', (c, check) async {
    await c.play(clips[walk]);
    await elapse(c, const Duration(seconds: 1));
    check(near(c.state.positionSeconds, 1), 'advances with time');
    await c.play(clips[walk], speed: 2);
    await elapse(c, const Duration(milliseconds: 500));
    check(near(c.state.positionSeconds, 1), 'speed 2 advances twice as fast');
  });

  await scenario('pause and resume', (c, check) async {
    await c.pause();
    check(c.state.phase == ARModelAnimationPhase.idle, 'pause when idle is a no-op');
    await c.resume();
    check(c.state.phase == ARModelAnimationPhase.idle, 'resume when idle is a no-op');

    await c.play(clips[walk]);
    await elapse(c, const Duration(milliseconds: 500));
    await c.pause();
    check(c.state.phase == ARModelAnimationPhase.paused, 'pause pauses');
    final held = c.state.positionSeconds;
    await elapse(c, const Duration(seconds: 1));
    check(near(c.state.positionSeconds, held), 'a paused clip does not advance');
    await c.resume();
    check(c.state.phase == ARModelAnimationPhase.playing, 'resume plays');
    check(near(c.state.positionSeconds, held), 'resume continues where it stopped');
  });

  await scenario('completion', (c, check) async {
    await c.play(clips[walk]);
    await elapse(c, const Duration(seconds: 3));
    check(c.state.phase == ARModelAnimationPhase.completed, 'a clip that ends completes');
    check(near(c.state.positionSeconds, 2), 'and holds its last frame');
    await c.resume();
    check(c.state.phase == ARModelAnimationPhase.playing, 'resume replays a completed clip');
    check(near(c.state.positionSeconds, 0), 'from the start');
  });

  await scenario('looping', (c, check) async {
    await c.play(clips[walk], loop: true);
    await elapse(c, const Duration(seconds: 3));
    check(c.state.phase == ARModelAnimationPhase.playing, 'a looping clip never completes');
    check(near(c.state.positionSeconds, 1), 'its position wraps');
  });

  await scenario('clip with no length', (c, check) async {
    await c.play(clips[pose]);
    check(c.state.phase == ARModelAnimationPhase.completed, 'completes at once');
    await c.play(clips[pose], loop: true);
    check(c.state.phase == ARModelAnimationPhase.playing, 'but a looping one keeps playing');
  });

  await scenario('seek', (c, check) async {
    Object? error;
    try {
      await c.seek(1);
    } catch (e) {
      error = e;
    }
    check(error is StateError, 'seek without a clip throws StateError');

    await c.play(clips[walk]);
    await c.seek(1.5);
    check(near(c.state.positionSeconds, 1.5), 'seek moves the position');
    await c.seek(99);
    check(near(c.state.positionSeconds, 2), 'seek is capped at the end');
    await c.seek(-5);
    check(near(c.state.positionSeconds, 0), 'seek is floored at 0');

    await c.seek(2);
    await elapse(c, const Duration(milliseconds: 100));
    if (c.state.phase == ARModelAnimationPhase.completed) {
      await c.seek(0.5);
      check(
        c.state.phase == ARModelAnimationPhase.paused,
        'seeking a completed clip back leaves it paused',
      );
    }
  });

  await scenario('stop', (c, check) async {
    await c.play(clips[walk]);
    await c.stop();
    check(c.state == const ARModelAnimationState.idle(), 'stop returns to idle');
    await c.stop();
    check(c.state == const ARModelAnimationState.idle(), 'stopping twice is fine');
  });

  await scenario('stream', (c, check) async {
    final seen = <ARModelAnimationState>[];
    final sub = c.stateStream.listen(seen.add);
    await c.play(clips[walk]);
    await c.pause();
    await c.pause();
    await settle();
    await sub.cancel();
    var repeats = false;
    for (var i = 1; i < seen.length; i++) {
      if (seen[i] == seen[i - 1]) repeats = true;
    }
    check(!repeats, 'never emits the same state twice in a row');
    check(
      seen.isNotEmpty && seen.last.phase == ARModelAnimationPhase.paused,
      'the last event matches the current state',
    );
  });

  // dispose gets its own controller because the shared harness disposes too.
  final disposable = create(clips);
  var closed = false;
  final doneSub = disposable.stateStream.listen((_) {}, onDone: () => closed = true);
  try {
    await disposable.dispose();
    await disposable.dispose();
    await settle();
    if (!closed) violations.add('dispose: stateStream is not closed');
    Object? error;
    try {
      await disposable.play(clips[walk]);
    } catch (e) {
      error = e;
    }
    if (error is! StateError) {
      violations.add('dispose: play after dispose must throw StateError');
    }
  } catch (error) {
    violations.add('dispose: threw unexpectedly: $error');
  } finally {
    await doneSub.cancel();
  }

  return violations;
}
