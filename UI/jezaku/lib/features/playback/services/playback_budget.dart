/// The outcome of asking for a decoder slot.
class PlaybackGrant {
  const PlaybackGrant.granted({this.preemptedId}) : granted = true;

  const PlaybackGrant.denied()
      : granted = false,
        preemptedId = null;

  final bool granted;

  /// The player that lost its slot to make room. The caller pauses and
  /// releases it. Null when nobody was bumped.
  final String? preemptedId;
}

/// Limits how many players may use a video decoder at once. Phones have a
/// small, device-dependent number of hardware decoders, and the AR camera
/// needs headroom, so only a couple of frames may play at a time.
class PlaybackBudget {
  PlaybackBudget({this.maxActive = 2}) {
    if (maxActive < 1) {
      throw ArgumentError.value(maxActive, 'maxActive', 'Must be at least 1.');
    }
  }

  final int maxActive;

  // Oldest holder first.
  final List<String> _holders = <String>[];

  List<String> get holders => List<String>.unmodifiable(_holders);
  int get activeCount => _holders.length;
  bool holds(String id) => _holders.contains(id);

  /// Asks for a slot for [id].
  ///
  /// A player that already holds one keeps it. A free slot is granted. When
  /// all slots are taken, only a [focused] player gets one, by taking it from
  /// the longest-running holder; others are denied and should show a poster.
  PlaybackGrant acquire(String id, {bool focused = false}) {
    if (id.trim().isEmpty) {
      throw ArgumentError.value(id, 'id', 'Must not be blank.');
    }
    if (_holders.contains(id)) {
      return const PlaybackGrant.granted();
    }
    if (_holders.length < maxActive) {
      _holders.add(id);
      return const PlaybackGrant.granted();
    }
    if (!focused) {
      return const PlaybackGrant.denied();
    }
    final preempted = _holders.removeAt(0);
    _holders.add(id);
    return PlaybackGrant.granted(preemptedId: preempted);
  }

  /// Gives the slot back. Safe to call for a player that holds none.
  void release(String id) {
    _holders.remove(id);
  }

  /// Gives every slot back (the AR session ended).
  void releaseAll() {
    _holders.clear();
  }
}
