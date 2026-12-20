import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jejaku/app/navigation/app_routes.dart';
import 'package:jejaku/app/widgets/main_navigation_bar.dart';
import 'package:jejaku/features/ar_viewer/screens/ar_viewer_screen.dart';
import 'package:jejaku/features/gallery/screens/gallery_screen.dart';
import 'package:jejaku/features/home/screens/home_screen.dart';
import 'package:jejaku/features/home/states/anchor_providers.dart';
import 'package:jejaku/features/home/states/viewer_location_provider.dart';
import 'package:jejaku/features/profile/screens/profile_screen.dart';
import 'package:jejaku/features/social/screens/social_hub_screen.dart';
import 'package:jejaku/features/trails/models/ar_trail_route.dart';
import 'package:jejaku/l10n/l10n.dart';
import 'package:jejaku/features/trails/models/ar_trail_session.dart';
import 'package:jejaku/features/trails/presentation/active_trail_route_presentation.dart';
import 'package:jejaku/features/trails/states/ar_trail_session_providers.dart';
import 'package:jejaku/features/trails/presentation/trail_route_text.dart';
import 'package:jejaku/features/trails/widgets/active_ar_trail_banner.dart';
import 'package:jejaku/features/trails/widgets/active_trail_end_dialog.dart';
import 'package:jejaku/features/trails/widgets/active_trail_route_sheet.dart';
import 'package:jejaku/features/trails/widgets/active_trail_snackbars.dart';
import 'package:jejaku/features/trails/widgets/ar_trail_snackbars.dart';
import 'package:jejaku/features/virtual_wall/states/wall_providers.dart';

/// The app shell: the five tabs, the capture button and the active trail
/// banner, plus the orchestration of resuming, finishing and ending the active
/// trail. The route sheet, end dialog and snackbars live in
/// `features/trails/widgets/`, the rules behind them in
/// `features/trails/presentation/active_trail_route_presentation.dart`.
class MainScreen extends ConsumerStatefulWidget {
  const MainScreen({super.key});

  @override
  ConsumerState<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends ConsumerState<MainScreen> {
  int _currentIndex = MainTab.home;
  ARTrailProgress? _openRouteSheetProgress;

  @override
  Widget build(BuildContext context) {
    ref.listen<ARTrailProgress?>(activeARTrailProgressProvider, (_, next) {
      _closeRouteSheetIfActiveTrailChanged(next);
    });

    final trailProgress = ref.watch(activeARTrailProgressProvider);
    final activeProgress = trailProgress == null || trailProgress.isFinished
        ? null
        : trailProgress;
    final anchorsById = {
      for (final anchor in ref.watch(nearbyAnchorsProvider)) anchor.id: anchor,
    };
    final wallLinkedMemoryIds = {
      for (final wall in ref.watch(arWallsProvider)) ...wall.linkedMemoryIds,
    };
    final viewerOrigin = ref.watch(viewerLocationProvider);
    final activeRoute = activeProgress == null
        ? null
        : activeTrailRouteFor(
            activeProgress,
            anchorsById,
            wallLinkedMemoryIds,
            viewerOrigin,
          );
    final activeLeg = activeRoute?.legAfterPoint(
      activeProgress?.currentMemoryId ?? '',
    );
    final activeMissingStopPoint = activeProgress == null || activeRoute == null
        ? null
        : activeTrailMissingStopPoint(activeProgress, activeRoute);
    final activeMissingStopLabel = activeMissingStopPoint == null
        ? null
        : missingRoutePointText(context.l10n, activeMissingStopPoint);

    final bannerInFlow = _currentIndex >= MainTab.social;
    Widget buildBanner(ARTrailProgress progress) => ActiveARTrailBanner(
          progress: progress,
          onResume: () => _resumeTrail(progress),
          onDismiss: () {
            unawaited(_confirmEndTrail(progress));
          },
          currentStopTitle: anchorsById[progress.currentMemoryId]?.title,
          nextStopTitle: activeLeg?.to.title,
          nextLegLabel: activeLeg == null
              ? null
              : '${trailRouteDistanceText(context.l10n, activeLeg.distanceMeters)} '
                  '${activeLeg.directionLabel}',
          remainingEffortLabel: activeRoute == null
              ? null
              : trailProgressRemainingText(context.l10n, progress, activeRoute),
          missingStopLabel: activeMissingStopLabel,
          onOpenMissingStop: activeMissingStopPoint == null
              ? null
              : () => _jumpToTrailStop(
                    progress,
                    activeMissingStopPoint.memoryId,
                  ),
          onOpenRoute: activeRoute == null
              ? null
              : () => _showActiveTrailRouteSheet(progress, activeRoute),
          onFinish: canFinishTrail(progress)
              ? () => _finishTrail(expectedProgress: progress)
              : null,
        );

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: Column(
              children: [
                Expanded(
                  child: IndexedStack(
                    index: _currentIndex,
                    children: [
                      HomeScreen(
                        onOpenTrailProfile: () {
                          setState(() => _currentIndex = MainTab.profile);
                        },
                      ),
                      _currentIndex == MainTab.arView
                          ? const ARViewerScreen()
                          : const SizedBox.shrink(),
                      const SocialHubScreen(),
                      const GalleryScreen(),
                      const ProfileScreen(),
                    ],
                  ),
                ),
                // On tabs that scroll a list to the bottom the banner takes
                // its own row, so it never covers the last items.
                if (activeProgress != null && bannerInFlow)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      JzSpacing.lg,
                      JzSpacing.sm,
                      JzSpacing.lg,
                      JzSpacing.lg,
                    ),
                    child: buildBanner(activeProgress),
                  ),
              ],
            ),
          ),
          if (activeProgress != null && !bannerInFlow)
            Positioned(
              left: JzSpacing.lg,
              right: JzSpacing.lg,
              bottom: 92,
              child: buildBanner(activeProgress),
            ),
        ],
      ),
      bottomNavigationBar: MainNavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          setState(() => _currentIndex = index);
        },
      ),
      floatingActionButton:
          _currentIndex == MainTab.home || _currentIndex == MainTab.arView
              ? FloatingActionButton.extended(
                  tooltip: 'Capture a memory',
                  onPressed: () => _openCamera(),
                  icon: const Icon(Icons.add_a_photo),
                  label: const Text('Capture'),
                )
              : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }

  void _openCamera() {
    Navigator.pushNamed(context, AppRoutes.camera);
  }

  void _resumeTrail(ARTrailProgress activeProgress) {
    Navigator.pushNamed(
      context,
      AppRoutes.arViewer,
      arguments: ARViewerArgs.resume(activeProgress),
    );
  }

  void _finishTrail({ARTrailProgress? expectedProgress}) {
    final messenger = ScaffoldMessenger.of(context);
    final progress = expectedProgress == null
        ? ref.read(activeARTrailProgressProvider)
        : _matchingActiveTrailOrNotify(expectedProgress);
    if (progress == null) {
      return;
    }
    if (!canFinishTrail(progress)) {
      showActiveTrailNotReadySnackBar(
        messenger: ScaffoldMessenger.of(context),
        l10n: context.l10n,
        progress: progress,
        onResume: _resumeTrail,
      );
      return;
    }
    final session = progress.session;
    final unlocks = ref.read(activeARTrailProgressProvider.notifier).finish();

    showARTrailCompletionSnackBar(
      messenger: messenger,
      l10n: context.l10n,
      unlocks: unlocks,
      isSaved: ref.read(savedARTrailsProvider.notifier).isSaved(session),
      onSave: () => _saveTrail(session),
    );
  }

  void _saveTrail(ARTrailSession session) {
    final messenger = ScaffoldMessenger.of(context);
    final unlocks = ref.read(savedARTrailsProvider.notifier).save(session);

    showARTrailSavedSnackBar(
      messenger: messenger,
      l10n: context.l10n,
      unlocks: unlocks,
      onReplay: () => _replayTrail(session),
    );
  }

  void _replayTrail(ARTrailSession session) {
    Navigator.pushNamed(
      context,
      AppRoutes.arViewer,
      arguments: ARViewerArgs.trail(session),
    );
  }

  void _showActiveTrailRouteSheet(
    ARTrailProgress progress,
    ARTrailRoute route,
  ) {
    _openRouteSheetProgress = progress;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return Consumer(
          builder: (context, sheetRef, child) {
            final activeProgress =
                sheetRef.watch(activeARTrailProgressProvider);
            final sheetProgress = isSameActiveTrail(progress, activeProgress)
                ? activeProgress!
                : progress;

            return ActiveTrailRouteSheet(
              progress: sheetProgress,
              route: route,
              onResume: () {
                _closeActiveRouteSheet(sheetContext);
                _resumeActiveTrailFrom(sheetProgress);
              },
              onSelectStop: (memoryId) {
                _closeActiveRouteSheet(sheetContext);
                _jumpToTrailStop(sheetProgress, memoryId);
              },
              onOpenStopDetails: (memoryId) {
                _closeActiveRouteSheet(sheetContext);
                _openTrailStopDetailsFrom(sheetProgress, memoryId);
              },
              onDismiss: () {
                unawaited(
                  _confirmEndTrail(sheetProgress).then((didEnd) {
                    if (didEnd && sheetContext.mounted) {
                      _closeActiveRouteSheet(sheetContext);
                    }
                  }),
                );
              },
              onFinish: canFinishTrail(sheetProgress)
                  ? () {
                      _closeActiveRouteSheet(sheetContext);
                      _finishTrail(expectedProgress: sheetProgress);
                    }
                  : null,
            );
          },
        );
      },
    ).whenComplete(() {
      _openRouteSheetProgress = null;
    });
  }

  void _closeActiveRouteSheet(BuildContext sheetContext) {
    _openRouteSheetProgress = null;
    Navigator.of(sheetContext).pop();
  }

  void _closeRouteSheetIfActiveTrailChanged(
    ARTrailProgress? currentProgress,
  ) {
    final routeSheetProgress = _openRouteSheetProgress;
    if (routeSheetProgress == null ||
        isSameActiveTrail(routeSheetProgress, currentProgress)) {
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final latestRouteSheetProgress = _openRouteSheetProgress;
      if (!mounted || latestRouteSheetProgress == null) {
        return;
      }

      final latestProgress = ref.read(activeARTrailProgressProvider);
      if (isSameActiveTrail(latestRouteSheetProgress, latestProgress)) {
        return;
      }

      _openRouteSheetProgress = null;
      unawaited(
        Navigator.of(context).maybePop().then((_) {
          if (mounted) {
            _showActiveTrailChanged(latestProgress);
          }
        }),
      );
    });
  }

  void _resumeActiveTrailFrom(ARTrailProgress progress) {
    final currentProgress = _matchingActiveTrailOrNotify(progress);
    if (currentProgress == null) {
      return;
    }

    _resumeTrail(currentProgress);
  }

  void _jumpToTrailStop(ARTrailProgress progress, String memoryId) {
    final currentProgress = _matchingActiveTrailOrNotify(progress);
    if (currentProgress == null) {
      return;
    }

    ref.read(activeARTrailProgressProvider.notifier).focusMemory(memoryId);
    final focusedProgress = ref.read(activeARTrailProgressProvider);
    if (focusedProgress == null || focusedProgress.isFinished) {
      _showActiveTrailChanged(focusedProgress);
      return;
    }
    _resumeTrail(focusedProgress);
  }

  void _openTrailStopDetailsFrom(ARTrailProgress progress, String memoryId) {
    final currentProgress = _matchingActiveTrailOrNotify(progress);
    if (currentProgress == null) {
      return;
    }

    Navigator.pushNamed(
      context,
      AppRoutes.memoryDetails,
      arguments: memoryId,
    );
  }

  Future<bool> _confirmEndTrail(ARTrailProgress progress) async {
    final liveProgress = _matchingActiveTrailOrNotify(progress);
    if (liveProgress == null) {
      return true;
    }

    final decision = await showActiveTrailEndDialog(
      context: context,
      progress: liveProgress,
      canFinish: canFinishTrail(liveProgress),
    );

    if (!mounted ||
        decision == null ||
        decision == ActiveTrailEndDecision.cancel) {
      return false;
    }

    final currentProgress = _matchingActiveTrailOrNotify(liveProgress);
    if (currentProgress == null) {
      return true;
    }

    if (decision == ActiveTrailEndDecision.finish) {
      _finishTrail(expectedProgress: liveProgress);
      return true;
    }

    ref.read(activeARTrailProgressProvider.notifier).clear();
    showActiveTrailEndedSnackBar(
      messenger: ScaffoldMessenger.of(context),
      l10n: context.l10n,
      onUndo: () => _restoreEndedTrail(currentProgress),
    );
    return true;
  }

  ARTrailProgress? _matchingActiveTrailOrNotify(ARTrailProgress expected) {
    final currentProgress = ref.read(activeARTrailProgressProvider);
    if (!isSameActiveTrail(expected, currentProgress)) {
      _showActiveTrailChanged(currentProgress);
      return null;
    }
    return currentProgress;
  }

  void _showActiveTrailChanged(ARTrailProgress? currentProgress) {
    showActiveTrailChangedSnackBar(
      messenger: ScaffoldMessenger.of(context),
      l10n: context.l10n,
      currentProgress: currentProgress,
      onResume: _resumeTrail,
    );
  }

  void _restoreEndedTrail(ARTrailProgress progress) {
    final currentProgress = ref.read(activeARTrailProgressProvider);
    final messenger = ScaffoldMessenger.of(context);
    if (currentProgress != null && !currentProgress.isFinished) {
      _showActiveTrailChanged(currentProgress);
      return;
    }

    ref.read(activeARTrailProgressProvider.notifier).restore(progress);
    final restoredProgress = ref.read(activeARTrailProgressProvider);
    if (!mounted || restoredProgress == null || restoredProgress.isFinished) {
      return;
    }

    showActiveTrailRestoredSnackBar(
      messenger: messenger,
      l10n: context.l10n,
      restoredProgress: restoredProgress,
      onResume: _resumeTrail,
    );
  }
}
