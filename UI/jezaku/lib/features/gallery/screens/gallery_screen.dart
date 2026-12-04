import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jejaku/app/navigation/app_routes.dart';
import 'package:jejaku/features/gallery/presentation/gallery_presentation.dart';
import 'package:jejaku/features/gallery/widgets/gallery_empty_state.dart';
import 'package:jejaku/features/gallery/widgets/gallery_filter_bar.dart';
import 'package:jejaku/features/gallery/widgets/gallery_spatial_trail.dart';
import 'package:jejaku/features/gallery/widgets/gallery_tile.dart';
import 'package:jejaku/features/home/models/anchor_map_point.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/services/anchor_map_projection_service.dart';
import 'package:jejaku/features/home/states/anchor_providers.dart';
import 'package:jejaku/features/home/states/viewer_location_provider.dart';
import 'package:jejaku/features/home/widgets/memory_empty_state.dart';

/// The owner's memories as a grid, filtered by view and media type, sorted,
/// with the nearest ones as a spatial trail above it.
///
/// The screen keeps the chosen view, media filter and sort and the navigation;
/// the filtering and wording rules live in
/// `presentation/gallery_presentation.dart`, the pieces in `widgets/`.
class GalleryScreen extends ConsumerStatefulWidget {
  const GalleryScreen({super.key});

  @override
  ConsumerState<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends ConsumerState<GalleryScreen> {
  static const _mapProjectionService = AnchorMapProjectionService();
  static const _mapRadiusMeters = 100.0;

  GalleryView _view = GalleryView.all;
  GallerySortOption _sort = GallerySortOption.newest;
  GalleryMediaFilter _mediaFilter = GalleryMediaFilter.all;

  @override
  Widget build(BuildContext context) {
    final origin = ref.watch(viewerLocationProvider);
    final anchors = ref.watch(nearbyAnchorsProvider);
    final items = galleryItemsFor(
      anchors: anchors,
      view: _view,
      mediaFilter: _mediaFilter,
      sort: _sort,
      origin: origin,
    );
    final spatialPoints = _mapProjectionService.pointsFor(
      anchors: items,
      originLatitude: origin.latitude,
      originLongitude: origin.longitude,
      useCoordinateDistance: origin.isLive,
      radiusMeters: _mapRadiusMeters,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Gallery'),
        actions: [
          GallerySortMenu(
            selected: _sort,
            onSelected: (sort) {
              setState(() => _sort = sort);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(gallerySortedMessage(sort))),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          GalleryFilterBar(
            view: _view,
            mediaFilter: _mediaFilter,
            itemCount: items.length,
            onViewChanged: (view) => setState(() => _view = view),
            onMediaFilterChanged: (filter) {
              setState(() => _mediaFilter = filter);
            },
          ),
          if (items.isNotEmpty)
            GallerySpatialTrail(
              points: spatialPoints,
              onOpenMemory: _openMemoryDetails,
              onStartArTrail: spatialPoints.isEmpty
                  ? null
                  : () => _openArTrail(spatialPoints),
            ),
          Expanded(
            child: anchors.isEmpty
                ? MemoryEmptyState(
                    hasAnyMemories: false,
                    onCapture: () =>
                        Navigator.pushNamed(context, AppRoutes.camera),
                    onResetFilter: () {},
                  )
                : items.isEmpty
                    ? GalleryEmptyState(
                        view: _view,
                        onShowAll: () =>
                            setState(() => _view = GalleryView.all),
                      )
                    : GridView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio: 0.8,
                        ),
                        itemCount: items.length,
                        itemBuilder: (context, index) {
                          return GalleryTile(anchor: items[index], index: index);
                        },
                      ),
          ),
        ],
      ),
    );
  }

  void _openMemoryDetails(AnchorMemory anchor) {
    Navigator.pushNamed(
      context,
      AppRoutes.memoryDetails,
      arguments: anchor.id,
    );
  }

  void _openArTrail(List<AnchorMapPoint> points) {
    final session = galleryTrailSessionFor(points);
    if (session == null) {
      return;
    }
    Navigator.pushNamed(
      context,
      AppRoutes.arViewer,
      arguments: ARViewerArgs.trail(session),
    );
  }
}
