import 'package:flutter/painting.dart' show Alignment;
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/services/ar_overlay_layout.dart';

class _Card {
  const _Card(this.id, this.x, this.y);
  final String id;
  final double x;
  final double y;
}

List<AROverlayPlacement<_Card>> _place(
  List<_Card> cards, {
  String? focusedId,
}) {
  return AROverlayLayout.place<_Card>(
    cards,
    idOf: (card) => card.id,
    projectedAlignmentOf: (card) => Alignment(card.x, card.y),
    focusedId: focusedId,
  );
}

void main() {
  group('place', () {
    test('returns nothing for no cards', () {
      expect(_place(const []), isEmpty);
    });

    test('a lone card keeps its projected position', () {
      final result = _place(const [_Card('a', 0.3, -0.5)]);

      expect(result.single.alignment, const Alignment(0.3, -0.5));
      expect(result.single.isFocused, isFalse);
    });

    test('the focused card is pinned just above centre', () {
      final result = _place(
        const [_Card('a', 0.9, 0.7)],
        focusedId: 'a',
      );

      expect(result.single.alignment, AROverlayLayout.focusedAlignment);
      expect(result.single.isFocused, isTrue);
    });

    test('a card on top of the focused one moves to the first free row', () {
      final result = _place(
        const [_Card('focus', 0, 0), _Card('b', 0, -0.1)],
        focusedId: 'focus',
      );

      // The focused card takes (0, -0.1). b projects to the same spot; its
      // candidate rows are -0.1 (0 away), -0.32 (0.22), 0.12 (0.22), all
      // closer than 0.34, then -0.54 (0.44 away): the first free one.
      expect(result[1].alignment.x, 0);
      expect(result[1].alignment.y, closeTo(-0.54, 1e-9));
    });

    test('cards far enough apart stay where they project', () {
      final result = _place(const [
        _Card('a', -0.7, 0),
        _Card('b', 0.7, 0),
      ]);

      expect(result[0].alignment, const Alignment(-0.7, 0));
      expect(result[1].alignment, const Alignment(0.7, 0));
    });

    test('an overlapping card takes the first free row above or below', () {
      final result = _place(const [
        _Card('a', 0, 0),
        _Card('b', 0, 0.05),
      ]);

      // a keeps (0, 0). b's rows: 0.05 (0.05 from a), -0.17 (0.17), 0.27
      // (0.27) are all closer than 0.34; -0.39 (0.39) is the first free row.
      expect(result[1].alignment.y, closeTo(-0.39, 1e-9));
    });

    test('nudges are clamped to the screen edge', () {
      final result = _place(const [
        _Card('a', 0, 0.8),
        _Card('b', 0, 0.8),
      ]);

      // b's candidates: 0.8 (taken), 0.58 (0.22 from a, taken), 1.02 clamped
      // to 0.88 (0.08 from a, taken), 0.36 (0.44 from a, free).
      expect(result[1].alignment.y, closeTo(0.36, 1e-9));
      for (final placement in result) {
        expect(placement.alignment.y.abs(), lessThanOrEqualTo(0.88));
      }
    });

    test('falls back to the projected position when every row is taken', () {
      // Three cards stacked on one spot take its three free rows (0, -0.44,
      // 0.44); every later card keeps its projected spot rather than vanishing.
      final cards = [
        for (var i = 0; i < 6; i++) _Card('c$i', 0, 0),
      ];

      final result = _place(cards);

      expect(result, hasLength(6));
      expect(result.last.alignment, const Alignment(0, 0));
    });

    test('earlier cards win contested positions (input order is priority)', () {
      final result = _place(const [
        _Card('near', 0, 0),
        _Card('far', 0, 0),
      ]);

      expect(result[0].alignment, const Alignment(0, 0));
      expect(result[1].alignment, isNot(const Alignment(0, 0)));
    });

    test('a null focusedId focuses nothing', () {
      final result = _place(const [_Card('a', 0, 0)], focusedId: null);

      expect(result.single.isFocused, isFalse);
    });
  });

  group('opacity and scale', () {
    test('focused card is fully opaque and natural size', () {
      expect(AROverlayLayout.opacity(isFocused: true, projected: 0.1), 1.0);
      expect(AROverlayLayout.scale(isFocused: true, projected: 0.4), 1.0);
    });

    test('other cards fade but never below the legibility floor', () {
      expect(AROverlayLayout.opacity(isFocused: false, projected: 0.1), 0.48);
      expect(AROverlayLayout.opacity(isFocused: false, projected: 0.7), 0.7);
      expect(AROverlayLayout.opacity(isFocused: false, projected: 3), 1.0);
    });

    test('other cards keep their projected scale', () {
      expect(AROverlayLayout.scale(isFocused: false, projected: 0.6), 0.6);
    });
  });
}
