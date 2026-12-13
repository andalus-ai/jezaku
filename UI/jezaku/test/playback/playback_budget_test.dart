import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/playback/services/playback_budget.dart';

void main() {
  test('grants free slots up to the maximum', () {
    final budget = PlaybackBudget(maxActive: 2);

    expect(budget.acquire('a').granted, isTrue);
    expect(budget.acquire('b').granted, isTrue);
    expect(budget.activeCount, 2);
    expect(budget.holders, ['a', 'b']);
  });

  test('defaults to two slots', () {
    expect(PlaybackBudget().maxActive, 2);
  });

  test('a player that already holds a slot keeps it without a second one', () {
    final budget = PlaybackBudget(maxActive: 1);

    expect(budget.acquire('a').granted, isTrue);
    final again = budget.acquire('a');

    expect(again.granted, isTrue);
    expect(again.preemptedId, isNull);
    expect(budget.activeCount, 1);
  });

  test('an unfocused player is denied when every slot is taken', () {
    final budget = PlaybackBudget(maxActive: 1)..acquire('a');

    final grant = budget.acquire('b');

    expect(grant.granted, isFalse);
    expect(grant.preemptedId, isNull);
    expect(budget.holders, ['a']);
  });

  test('a focused player takes the slot of the longest-running holder', () {
    final budget = PlaybackBudget(maxActive: 2)
      ..acquire('a')
      ..acquire('b');

    final grant = budget.acquire('c', focused: true);

    expect(grant.granted, isTrue);
    expect(grant.preemptedId, 'a');
    expect(budget.holders, ['b', 'c']);
  });

  test('a released slot can be used by the next player', () {
    final budget = PlaybackBudget(maxActive: 1)..acquire('a');

    budget.release('a');

    expect(budget.holds('a'), isFalse);
    expect(budget.acquire('b').granted, isTrue);
  });

  test('releasing a player that holds nothing is harmless', () {
    final budget = PlaybackBudget()..acquire('a');

    budget.release('zzz');

    expect(budget.holders, ['a']);
  });

  test('releaseAll frees every slot', () {
    final budget = PlaybackBudget()
      ..acquire('a')
      ..acquire('b');

    budget.releaseAll();

    expect(budget.activeCount, 0);
  });

  test('the holders list cannot be changed by the caller', () {
    final budget = PlaybackBudget()..acquire('a');

    expect(() => budget.holders.add('b'), throwsUnsupportedError);
  });

  test('rejects a blank id and a maximum below one', () {
    expect(() => PlaybackBudget(maxActive: 0), throwsArgumentError);
    expect(() => PlaybackBudget().acquire('  '), throwsArgumentError);
  });
}
