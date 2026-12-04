import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing;
import 'package:jejaku/features/gallery/presentation/gallery_presentation.dart';

/// The sort menu of the gallery app bar.
class GallerySortMenu extends StatelessWidget {
  const GallerySortMenu({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final GallerySortOption selected;
  final ValueChanged<GallerySortOption> onSelected;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<GallerySortOption>(
      tooltip: 'Sort',
      icon: const Icon(Icons.sort),
      initialValue: selected,
      onSelected: onSelected,
      itemBuilder: (context) {
        return [
          for (final sort in GallerySortOption.values)
            CheckedPopupMenuItem(
              value: sort,
              checked: selected == sort,
              child: Text(sort.menuLabel),
            ),
        ];
      },
    );
  }
}

/// The view selector, the result count with a "Show all" shortcut and, in the
/// media view, the media type chips.
class GalleryFilterBar extends StatelessWidget {
  const GalleryFilterBar({
    super.key,
    required this.view,
    required this.mediaFilter,
    required this.itemCount,
    required this.onViewChanged,
    required this.onMediaFilterChanged,
  });

  final GalleryView view;
  final GalleryMediaFilter mediaFilter;
  final int itemCount;
  final ValueChanged<GalleryView> onViewChanged;
  final ValueChanged<GalleryMediaFilter> onMediaFilterChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SegmentedButton<GalleryView>(
              segments: [
                for (final option in GalleryView.values)
                  ButtonSegment(value: option, label: Text(option.label)),
              ],
              selected: {view},
              onSelectionChanged: (selection) => onViewChanged(selection.first),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  galleryCountLabel(
                    count: itemCount,
                    view: view,
                    mediaFilter: mediaFilter,
                  ),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              if (view != GalleryView.all && itemCount > 0)
                TextButton.icon(
                  onPressed: () => onViewChanged(GalleryView.all),
                  icon: const Icon(Icons.clear_all, size: 18),
                  label: const Text('Show all'),
                ),
            ],
          ),
        ),
        if (view == GalleryView.media)
          SizedBox(
            height: 44,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: JzSpacing.lg),
              scrollDirection: Axis.horizontal,
              children: [
                for (final filter in GalleryMediaFilter.values)
                  Padding(
                    padding: const EdgeInsets.only(right: JzSpacing.sm),
                    child: ChoiceChip(
                      label: Text(filter.label),
                      selected: mediaFilter == filter,
                      onSelected: (_) => onMediaFilterChanged(filter),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
