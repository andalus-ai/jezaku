import 'package:flutter/painting.dart' show Alignment;

/// One fallback card with the screen position chosen for it.
class AROverlayPlacement<T> {
  const AROverlayPlacement({
    required this.item,
    required this.alignment,
    required this.isFocused,
  });

  final T item;
  final Alignment alignment;
  final bool isFocused;
}

/// Lays out the 2D fallback cards drawn over the camera so they do not sit on
/// top of one another.
///
/// The focused card is pinned just above centre. Every other card starts at
/// the screen position its anchor projects to; if that spot is already taken it
/// tries the rows above and below (nearest first) and keeps the first free
/// one, or its projected spot when none is free. Input order is draw order, so
/// earlier (focused, then nearest) cards win the contested positions.
///
/// Pure and framework-free apart from [Alignment], so it is unit tested
/// without a widget tree.
abstract final class AROverlayLayout {
  /// Where the focused card sits.
  static const Alignment focusedAlignment = Alignment(0, -0.1);

  /// Cards never float closer to the screen edge than this (alignment units).
  static const double maxAbsY = 0.88;

  /// Vertical nudges tried, in order, to avoid a neighbour.
  static const List<double> rowOffsets = <double>[0, -0.22, 0.22, -0.44, 0.44];

  /// Two cards collide when closer than both of these (alignment units).
  static const double collisionDx = 0.62;
  static const double collisionDy = 0.34;

  /// Distant cards fade but stay legible.
  static const double minOpacity = 0.48;

  static List<AROverlayPlacement<T>> place<T>(
    Iterable<T> ordered, {
    required String Function(T item) idOf,
    required Alignment Function(T item) projectedAlignmentOf,
    required String? focusedId,
  }) {
    final taken = <Alignment>[];
    final placements = <AROverlayPlacement<T>>[];
    for (final item in ordered) {
      final isFocused = idOf(item) == focusedId;
      final base = isFocused ? focusedAlignment : projectedAlignmentOf(item);
      final candidates = isFocused
          ? <Alignment>[base]
          : <Alignment>[
              for (final offset in rowOffsets)
                offset == 0
                    ? base
                    : Alignment(
                        base.x,
                        (base.y + offset).clamp(-maxAbsY, maxAbsY).toDouble(),
                      ),
            ];
      var selected = candidates.first;
      for (final candidate in candidates) {
        if (!_collides(candidate, taken)) {
          selected = candidate;
          break;
        }
      }
      taken.add(selected);
      placements.add(
        AROverlayPlacement<T>(
          item: item,
          alignment: selected,
          isFocused: isFocused,
        ),
      );
    }
    return placements;
  }

  /// The focused card is always fully opaque.
  static double opacity({required bool isFocused, required double projected}) {
    return isFocused ? 1.0 : projected.clamp(minOpacity, 1.0).toDouble();
  }

  /// The focused card is always drawn at natural size.
  static double scale({required bool isFocused, required double projected}) {
    return isFocused ? 1.0 : projected;
  }

  static bool _collides(Alignment candidate, List<Alignment> taken) {
    return taken.any(
      (other) =>
          (candidate.x - other.x).abs() < collisionDx &&
          (candidate.y - other.y).abs() < collisionDy,
    );
  }
}
