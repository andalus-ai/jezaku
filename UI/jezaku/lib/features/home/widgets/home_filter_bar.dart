import 'package:jejaku/features/home/models/home_filter.dart';
import 'package:jejaku/features/home/widgets/home_map_chips.dart';
import 'package:jejaku/l10n/l10n.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing;
import 'package:material_ui/material_ui.dart';

/// The scrolling row of filter chips above the Home memory list.
class HomeFilterBar extends StatelessWidget {
  const HomeFilterBar({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final HomeFilter selected;
  final ValueChanged<HomeFilter> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    String labelOf(HomeFilter filter) => switch (filter) {
          HomeFilter.nearby => l10n.homeFilterNearby,
          HomeFilter.ar => l10n.homeFilterAr,
          HomeFilter.media => l10n.homeFilterMedia,
          HomeFilter.private => l10n.homeFilterPrivate,
          HomeFilter.walls => l10n.homeFilterWalls,
          HomeFilter.needsCalibration => l10n.homeFilterNeedsCalibration,
        };

    return Semantics(
      container: true,
      label: l10n.homeFiltersLabel,
      child: SizedBox(
        height: 44,
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: JzSpacing.lg),
          scrollDirection: Axis.horizontal,
          children: [
            for (final filter in HomeFilter.values)
              HomeFilterChip(
                label: labelOf(filter),
                selected: filter == selected,
                onSelected: () => onSelected(filter),
              ),
          ],
        ),
      ),
    );
  }
}
