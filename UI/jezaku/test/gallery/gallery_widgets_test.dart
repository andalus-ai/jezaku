import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/gallery/presentation/gallery_presentation.dart';
import 'package:jejaku/features/gallery/widgets/gallery_empty_state.dart';
import 'package:jejaku/features/gallery/widgets/gallery_filter_bar.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pump(WidgetTester tester, Widget child) {
  return tester.pumpWidget(
    MaterialApp(home: Scaffold(body: child)),
  );
}

Widget _bar({
  GalleryView view = GalleryView.all,
  GalleryMediaFilter mediaFilter = GalleryMediaFilter.all,
  int itemCount = 3,
  ValueChanged<GalleryView>? onViewChanged,
  ValueChanged<GalleryMediaFilter>? onMediaFilterChanged,
}) {
  return GalleryFilterBar(
    view: view,
    mediaFilter: mediaFilter,
    itemCount: itemCount,
    onViewChanged: onViewChanged ?? (_) {},
    onMediaFilterChanged: onMediaFilterChanged ?? (_) {},
  );
}

void main() {
  group('GalleryFilterBar', () {
    testWidgets('shows every view and the count of the current one',
        (tester) async {
      await _pump(tester, _bar(view: GalleryView.private, itemCount: 1));

      for (final view in GalleryView.values) {
        expect(find.text(view.label), findsWidgets);
      }
      expect(find.text('1 private memory'), findsOneWidget);
    });

    testWidgets('choosing a view reports it', (tester) async {
      GalleryView? chosen;
      await _pump(tester, _bar(onViewChanged: (view) => chosen = view));

      await tester.tap(find.text('Review'));
      expect(chosen, GalleryView.review);
    });

    testWidgets('Show all appears away from All and returns to it',
        (tester) async {
      GalleryView? chosen;
      await _pump(
        tester,
        _bar(view: GalleryView.ar, onViewChanged: (view) => chosen = view),
      );

      await tester.tap(find.text('Show all'));
      expect(chosen, GalleryView.all);
    });

    testWidgets('no Show all on All or when nothing matches', (tester) async {
      await _pump(tester, _bar());
      expect(find.text('Show all'), findsNothing);

      await _pump(tester, _bar(view: GalleryView.ar, itemCount: 0));
      expect(find.text('Show all'), findsNothing);
    });

    testWidgets('media type chips only exist in the media view',
        (tester) async {
      await _pump(tester, _bar());
      expect(find.byType(ChoiceChip), findsNothing);

      GalleryMediaFilter? chosen;
      await _pump(
        tester,
        _bar(
          view: GalleryView.media,
          onMediaFilterChanged: (filter) => chosen = filter,
        ),
      );
      expect(find.byType(ChoiceChip), findsWidgets);

      await tester.tap(find.text('Photos'));
      expect(chosen, GalleryMediaFilter.photos);
    });
  });

  group('GallerySortMenu', () {
    testWidgets('lists every order and reports the chosen one',
        (tester) async {
      GallerySortOption? chosen;
      await _pump(
        tester,
        Align(
          alignment: Alignment.topRight,
          child: GallerySortMenu(
            selected: GallerySortOption.newest,
            onSelected: (sort) => chosen = sort,
          ),
        ),
      );

      await tester.tap(find.byTooltip('Sort'));
      await tester.pumpAndSettle();
      for (final sort in GallerySortOption.values) {
        expect(find.text(sort.menuLabel), findsOneWidget);
      }

      await tester.tap(find.text('Most reactions'));
      await tester.pumpAndSettle();
      expect(chosen, GallerySortOption.reactions);
    });
  });

  group('GalleryEmptyState', () {
    testWidgets('names the empty view and offers Show all', (tester) async {
      var shown = 0;
      await _pump(
        tester,
        GalleryEmptyState(
          view: GalleryView.private,
          onShowAll: () => shown++,
        ),
      );

      expect(find.text('No private memories'), findsOneWidget);

      await tester.tap(find.text('Show all'));
      expect(shown, 1);
    });
  });
}
