import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _arCoachmarkKey = 'jejaku.ar_coachmark_dismissed';

final arCoachmarkStoreProvider = Provider<ARCoachmarkStore>((ref) {
  return InMemoryARCoachmarkStore();
});

/// Whether the person has dismissed the getting-started card in the AR viewer.
abstract class ARCoachmarkStore {
  bool get isDismissed;

  set isDismissed(bool value);
}

class InMemoryARCoachmarkStore implements ARCoachmarkStore {
  @override
  bool isDismissed = false;
}

class SharedPreferencesARCoachmarkStore implements ARCoachmarkStore {
  const SharedPreferencesARCoachmarkStore({
    required SharedPreferences preferences,
    String key = _arCoachmarkKey,
  })  : _preferences = preferences,
        _key = key;

  final SharedPreferences _preferences;
  final String _key;

  @override
  bool get isDismissed => _preferences.getBool(_key) ?? false;

  @override
  set isDismissed(bool value) {
    unawaited(_preferences.setBool(_key, value));
  }
}

persistentARCoachmarkStoreOverride({
  required SharedPreferences preferences,
}) {
  return arCoachmarkStoreProvider.overrideWith((ref) {
    return SharedPreferencesARCoachmarkStore(preferences: preferences);
  });
}

/// `true` once the getting-started card was dismissed. [show] brings it back
/// (from the HUD settings sheet).
final arCoachmarkDismissedProvider =
    NotifierProvider<ARCoachmarkNotifier, bool>(ARCoachmarkNotifier.new);

class ARCoachmarkNotifier extends Notifier<bool> {
  @override
  bool build() => ref.read(arCoachmarkStoreProvider).isDismissed;

  void dismiss() => _set(true);

  void show() => _set(false);

  void _set(bool dismissed) {
    ref.read(arCoachmarkStoreProvider).isDismissed = dismissed;
    state = dismissed;
  }
}
