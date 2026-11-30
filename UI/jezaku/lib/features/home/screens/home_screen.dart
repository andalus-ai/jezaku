import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jejaku/app/navigation/app_routes.dart';
import 'package:jejaku/features/home/models/anchor_journey_step.dart';
import 'package:jejaku/features/home/models/anchor_map_point.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/presentation/trail_pulse_presentation.dart';
import 'package:jejaku/features/home/services/viewer_location_status.dart';
import 'package:jejaku/features/home/states/anchor_providers.dart';
import 'package:jejaku/features/home/states/viewer_location_provider.dart';
import 'package:jejaku/features/home/widgets/anchor_list_tile.dart';
import 'package:jejaku/features/home/widgets/continue_ar_trail_card.dart';
import 'package:jejaku/features/home/widgets/home_map_chips.dart';
import 'package:jejaku/features/home/widgets/home_map_grid.dart';
import 'package:jejaku/features/home/widgets/home_map_panels.dart';
import 'package:jejaku/features/home/widgets/memory_empty_state.dart';
import 'package:jejaku/features/home/widgets/trail_pulse_card.dart';
import 'package:jejaku/features/trails/models/ar_trail_session.dart';
import 'package:jejaku/features/trails/states/ar_trail_session_providers.dart';
import 'package:jejaku/features/virtual_wall/models/ar_wall.dart';
import 'package:jejaku/features/virtual_wall/states/wall_providers.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing, JzTypography;
import 'package:material_ui/material_ui.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({
    super.key,
    this.onOpenTrailProfile,
  });

  final VoidCallback? onOpenTrailProfile;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  static const _mapRadiusMeters = 100.0;

  String _filter = 'Nearby';

  List<AnchorMemory> _visibleAnchors(
    List<AnchorMemory> anchors,
    Set<String> wallLinkedMemoryIds,
  ) {
    return switch (_filter) {
      'Private' => anchors.where((anchor) => anchor.isPrivate).toList(),
      'AR' => anchors.where((anchor) => anchor.hasArExperience).toList(),
      'Media' => anchors.where((anchor) => anchor.hasMediaAttachment).toList(),
      'Walls' => anchors
          .where((anchor) => wallLinkedMemoryIds.contains(anchor.id))
          .toList(),
      'Needs Calibration' =>
        anchors.where((anchor) => anchor.needsCalibrationReview).toList(),
      _ => anchors,
    };
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final anchors = ref.watch(nearbyAnchorsProvider);
    final locationStatus = describeViewerLocation(
      ref.watch(viewerLocationProvider),
    );
    final activeTrailProgress = ref.watch(activeARTrailProgressProvider);
    final trailSummary = ref.watch(completedARTrailHistorySummaryProvider);
    final savedTrails = ref.watch(savedARTrailsProvider);
    final trailAchievements = ref.watch(arTrailAchievementsProvider);
    final trailLifetimeStats = ref.watch(arTrailLifetimeStatsProvider);
    final recentUnlocks = ref.watch(arTrailAchievementUnlocksProvider);
    final walls = ref.watch(arWallsProvider);
    final wallLinkedMemoryIds = _wallLinkedMemoryIds(walls);
    final visibleAnchors = _visibleAnchors(anchors, wallLinkedMemoryIds);
    final journeySteps = ref.watch(spatialJourneyProvider);
    final visibleAnchorIds = visibleAnchors.map((anchor) => anchor.id).toSet();
    final visibleJourneySteps = journeySteps
        .where((step) => visibleAnchorIds.contains(step.memory.id))
        .toList();
    final mapPoints =
        visibleJourneySteps.map((step) => step.point).toList(growable: false);
    final nearestPoint = mapPoints.isEmpty ? null : mapPoints.first;
    final firstTrailStep =
        visibleJourneySteps.isEmpty ? null : visibleJourneySteps.first;
    final wallLinkedVisibleCount = visibleAnchors
        .where((anchor) => wallLinkedMemoryIds.contains(anchor.id))
        .length;
    final hasActiveTrail =
        activeTrailProgress != null && !activeTrailProgress.isFinished;
    final shouldShowTrailPulse = !hasActiveTrail &&
        hasTrailPulse(
          trailSummary: trailSummary,
          savedTrails: savedTrails,
          recentUnlocks: recentUnlocks,
        );

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Jejaku',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Search',
            icon: const Icon(Icons.search),
            onPressed: () => Navigator.pushNamed(
              context,
              AppRoutes.memorySearch,
            ),
          ),
          IconButton(
            tooltip: 'Virtual walls',
            icon: const Icon(Icons.grid_view),
            onPressed: () {
              Navigator.pushNamed(context, AppRoutes.virtualWalls);
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            flex: 5,
            child: Container(
              width: double.infinity,
              color: colorScheme.surfaceContainerHighest,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: HomeMapGridPainter(
                        lineColor: colorScheme.outlineVariant,
                        primaryColor: colorScheme.primary,
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        return Stack(
                          children: [
                            ..._buildMapPins(
                              mapPoints,
                              constraints.biggest,
                            ),
                            HomeViewerPositionDot(size: constraints.biggest),
                          ],
                        );
                      },
                    ),
                  ),
                  Positioned(
                    top: 16,
                    left: 16,
                    child: HomeStatusPill(
                      icon: locationStatus.level ==
                              ViewerLocationStatusLevel.unavailable
                          ? Icons.location_disabled
                          : Icons.gps_fixed,
                      label: locationStatus.label,
                      color: _statusColor(locationStatus.level, colorScheme),
                    ),
                  ),
                  Positioned(
                    top: 16,
                    right: 16,
                    child: HomeMapContextPanel(
                      anchorCount: mapPoints.length,
                      radiusMeters: _mapRadiusMeters,
                      nearestPoint: nearestPoint,
                      wallLinkedCount: wallLinkedVisibleCount,
                      trailStopCount: visibleJourneySteps.length,
                      trailSummaryLabel: firstTrailStep?.remainingRouteLabel,
                    ),
                  ),
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 16,
                    child: HomeMapActionBar(
                      canStartTrail: journeySteps.isNotEmpty,
                      canStartArTrail: visibleJourneySteps.isNotEmpty,
                      onStartTrail: journeySteps.isEmpty
                          ? null
                          : () => _openMemoryDetails(journeySteps.first.memory),
                      onStartArTrail: visibleJourneySteps.isEmpty
                          ? null
                          : () => _openArTrail(visibleJourneySteps),
                      onOpenArView: () {
                        Navigator.pushNamed(context, AppRoutes.arViewer);
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            flex: 4,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colorScheme.surface,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
                boxShadow: [
                  BoxShadow(
                    blurRadius: 16,
                    color: colorScheme.shadow.withValues(alpha: 0.08),
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Nearby Memories',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              SizedBox(height: JzSpacing.xxs),
                              Text(
                                'Places and moments around you',
                                style: TextStyle(fontSize: JzTypography.label),
                              ),
                            ],
                          ),
                        ),
                        HomeCountBadge(count: visibleAnchors.length),
                      ],
                    ),
                  ),
                  SizedBox(
                    height: 44,
                    child: ListView(
                      padding: const EdgeInsets.symmetric(horizontal: JzSpacing.lg),
                      scrollDirection: Axis.horizontal,
                      children: [
                        HomeFilterChip(
                          label: 'Nearby',
                          selected: _filter == 'Nearby',
                          onSelected: () => setState(() => _filter = 'Nearby'),
                        ),
                        HomeFilterChip(
                          label: 'AR',
                          selected: _filter == 'AR',
                          onSelected: () => setState(() => _filter = 'AR'),
                        ),
                        HomeFilterChip(
                          label: 'Media',
                          selected: _filter == 'Media',
                          onSelected: () => setState(() => _filter = 'Media'),
                        ),
                        HomeFilterChip(
                          label: 'Private',
                          selected: _filter == 'Private',
                          onSelected: () => setState(() => _filter = 'Private'),
                        ),
                        HomeFilterChip(
                          label: 'Walls',
                          selected: _filter == 'Walls',
                          onSelected: () => setState(() => _filter = 'Walls'),
                        ),
                        HomeFilterChip(
                          label: 'Needs Calibration',
                          selected: _filter == 'Needs Calibration',
                          onSelected: () =>
                              setState(() => _filter = 'Needs Calibration'),
                        ),
                      ],
                    ),
                  ),
                  // Trail cards and the memory list scroll together, so a tall
                  // card on a short screen can never push the list off the sheet.
                  Expanded(
                    child: CustomScrollView(
                      slivers: [
                        if (hasActiveTrail)
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                              child: ContinueARTrailCard(
                                progress: activeTrailProgress,
                                currentStopTitle: _anchorTitleFor(
                                  anchors,
                                  activeTrailProgress,
                                ),
                                onResume: () =>
                                    _resumeArTrail(activeTrailProgress),
                              ),
                            ),
                          ),
                        if (shouldShowTrailPulse)
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                              child: TrailPulseCard(
                                summary: trailSummary,
                                savedTrails: savedTrails,
                                achievements: trailAchievements,
                                lifetimeStats: trailLifetimeStats,
                                recentUnlocks: recentUnlocks,
                                onOpenProfile: widget.onOpenTrailProfile,
                                onReplayTrail: _replayTrail,
                                onStartNearbyTrail: visibleJourneySteps.isEmpty
                                    ? null
                                    : () => _openArTrail(visibleJourneySteps),
                                onOpenRoute: _openTrailPulseRoute,
                              ),
                            ),
                          ),
                        if (visibleAnchors.isEmpty)
                          SliverFillRemaining(
                            hasScrollBody: false,
                            child: MemoryEmptyState(
                              hasAnyMemories: anchors.isNotEmpty,
                              onCapture: () => Navigator.pushNamed(
                                context,
                                AppRoutes.camera,
                              ),
                              onResetFilter: () =>
                                  setState(() => _filter = 'Nearby'),
                            ),
                          )
                        else
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                            sliver: SliverList.builder(
                              itemCount: visibleAnchors.length,
                              itemBuilder: (context, index) {
                                final anchor = visibleAnchors[index];
                                final linkedWalls = wallsLinkedToMemory(
                                  anchor.id,
                                  walls,
                                );
                                return AnchorListTile(
                                  anchor: anchor,
                                  linkedWallLabel:
                                      _linkedWallLabel(linkedWalls),
                                  onTap: () => _openMemoryDetails(anchor),
                                );
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _statusColor(
    ViewerLocationStatusLevel level,
    ColorScheme colorScheme,
  ) {
    return switch (level) {
      ViewerLocationStatusLevel.good => colorScheme.primary,
      ViewerLocationStatusLevel.fair => colorScheme.tertiary,
      ViewerLocationStatusLevel.poor => colorScheme.error,
      ViewerLocationStatusLevel.unavailable => colorScheme.outline,
    };
  }

  Set<String> _wallLinkedMemoryIds(List<ARWall> walls) {
    return {
      for (final wall in walls) ...wall.linkedMemoryIds,
    };
  }

  String? _linkedWallLabel(List<ARWall> walls) {
    if (walls.isEmpty) {
      return null;
    }
    if (walls.length == 1) {
      return walls.single.title;
    }
    return '${walls.length} virtual walls';
  }

  String? _anchorTitleFor(
    List<AnchorMemory> anchors,
    ARTrailProgress progress,
  ) {
    for (final anchor in anchors) {
      if (anchor.id == progress.currentMemoryId) {
        return anchor.title;
      }
    }
    return null;
  }

  List<Widget> _buildMapPins(List<AnchorMapPoint> points, Size size) {
    const pinWidth = 84.0;
    const pinHeight = 64.0;
    const edgePadding = 10.0;
    final mapRadius = homeMapRadiusFor(size);
    final center = Offset(size.width / 2, size.height / 2);

    return [
      for (final point in points)
        Positioned(
          left: (center.dx + point.eastFraction * mapRadius - pinWidth / 2)
              .clamp(edgePadding, size.width - pinWidth - edgePadding)
              .toDouble(),
          top: (center.dy - point.northFraction * mapRadius - pinHeight / 2)
              .clamp(edgePadding, size.height - pinHeight - edgePadding)
              .toDouble(),
          child: HomeMapPin(
            point: point,
            onTap: () => _openMemoryDetails(point.memory),
          ),
        ),
    ];
  }

  void _openMemoryDetails(AnchorMemory anchor) {
    Navigator.pushNamed(
      context,
      AppRoutes.memoryDetails,
      arguments: anchor.id,
    );
  }

  void _openArTrail(List<AnchorJourneyStep> steps) {
    if (steps.isEmpty) {
      return;
    }

    final memoryIds = [for (final step in steps) step.memory.id];
    Navigator.pushNamed(
      context,
      AppRoutes.arViewer,
      arguments: ARViewerArgs.trail(
        ARTrailSession.fromMemoryIds(
          title: 'Nearby memory trail',
          memoryIds: memoryIds,
          source: ARTrailSource.nearby,
        ),
      ),
    );
  }

  void _resumeArTrail(ARTrailProgress progress) {
    Navigator.pushNamed(
      context,
      AppRoutes.arViewer,
      arguments: ARViewerArgs.resume(progress),
    );
  }

  void _replayTrail(ARTrailSession session) {
    Navigator.pushNamed(
      context,
      AppRoutes.arViewer,
      arguments: ARViewerArgs.trail(session),
    );
  }

  void _openTrailPulseRoute(String routeName) {
    if (routeName == AppRoutes.root) {
      return;
    }
    Navigator.pushNamed(context, routeName);
  }
}
