import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jejaku/app/navigation/app_routes.dart';
import 'package:jejaku/features/home/presentation/memory_detail_presentation.dart';
import 'package:jejaku/features/home/services/anchor_media_resolver.dart';
import 'package:jejaku/features/home/states/anchor_providers.dart';
import 'package:jejaku/features/home/states/viewer_location_provider.dart';
import 'package:jejaku/features/home/widgets/memory_detail/linked_virtual_walls_card.dart';
import 'package:jejaku/features/home/widgets/memory_detail/memory_audit_timeline_card.dart';
import 'package:jejaku/features/home/widgets/memory_detail/memory_detail_action_bar.dart';
import 'package:jejaku/features/home/widgets/memory_detail/memory_detail_dialogs.dart';
import 'package:jejaku/features/home/widgets/memory_detail/memory_info_row.dart';
import 'package:jejaku/features/home/widgets/memory_detail/memory_media_attachment_card.dart';
import 'package:jejaku/features/home/widgets/memory_detail/memory_precision_card.dart';
import 'package:jejaku/features/home/widgets/memory_detail/memory_status_chips.dart';
import 'package:jejaku/features/home/widgets/memory_detail/nearby_anchors_card.dart';
import 'package:jejaku/features/home/widgets/memory_detail/spatial_journey_card.dart';
import 'package:jejaku/features/home/widgets/memory_preview.dart';
import 'package:jejaku/features/virtual_wall/models/ar_wall.dart';
import 'package:jejaku/features/virtual_wall/states/wall_providers.dart';

/// Everything known about one memory: preview, status, audit timeline, media,
/// spatial journey, linked walls, anchor precision and nearby anchors.
///
/// The screen only wires providers and navigation; each card lives in
/// `widgets/memory_detail/` and the labels they show in
/// `presentation/memory_detail_presentation.dart`.
class MemoryDetailScreen extends ConsumerWidget {
  const MemoryDetailScreen({
    super.key,
    required this.memoryId,
  });

  final String memoryId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final memories = ref.watch(nearbyAnchorsProvider);
    final memory = findMemoryById(memories, memoryId);

    if (memory == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Memory Details')),
        body: const Center(child: Text('Memory not found')),
      );
    }
    final journeyStep = ref.watch(spatialJourneyStepProvider(memory.id));
    final viewerOrigin = ref.watch(viewerLocationProvider);
    final linkedWalls = ref.watch(memoryLinkedWallsProvider(memory.id));
    final resolvedMedia = ref.watch(anchorResolvedMediaProvider(memory));
    final attachment = memory.mediaAttachment;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Memory Details'),
        actions: [
          IconButton(
            tooltip: 'Calibrate anchor',
            icon: const Icon(Icons.tune),
            onPressed: () => Navigator.pushNamed(
              context,
              AppRoutes.memoryCalibration,
              arguments: memory.id,
            ),
          ),
          IconButton(
            tooltip: 'Report memory',
            icon: const Icon(Icons.flag_outlined),
            onPressed: () => showReportMemoryDialog(context, ref, memory),
          ),
          IconButton(
            tooltip: 'Delete memory',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => confirmDeleteMemory(context, ref, memory),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(JzSpacing.lg),
        children: [
          MemoryPreview(memory: memory, resolvedMedia: resolvedMedia),
          const SizedBox(height: JzSpacing.lg),
          Text(
            memory.title,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: JzSpacing.sm),
          Text(memory.caption),
          const SizedBox(height: JzSpacing.lg),
          MemoryStatusChips(memory: memory),
          const SizedBox(height: JzSpacing.lg),
          MemoryAuditTimelineCard(
            memory: memory,
            onAcceptRecordingQualityReview:
                attachment?.needsRecordingQualityReview == true
                    ? () => acceptRecordingQualityReview(context, ref, memory)
                    : null,
          ),
          const SizedBox(height: JzSpacing.lg),
          if (attachment != null) ...[
            MemoryMediaAttachmentCard(
              memory: memory,
              attachment: attachment,
              resolvedMedia: resolvedMedia,
            ),
            const SizedBox(height: JzSpacing.lg),
          ],
          SpatialJourneyCard(
            step: journeyStep,
            onOpenMemory: (journeyMemory) => Navigator.pushReplacementNamed(
              context,
              AppRoutes.memoryDetails,
              arguments: journeyMemory.id,
            ),
          ),
          const SizedBox(height: JzSpacing.lg),
          if (linkedWalls.isNotEmpty) ...[
            LinkedVirtualWallsCard(
              walls: linkedWalls,
              onOpenWall: (wall) => Navigator.pushNamed(
                context,
                AppRoutes.virtualWallDetails,
                arguments: wall.id,
              ),
              onStartWallTrail: (ARWall wall) => Navigator.pushNamed(
                context,
                AppRoutes.arViewer,
                arguments: ARViewerArgs.trail(
                  wallTrailSessionFor(
                    wall: wall,
                    focusedMemory: memory,
                    memories: memories,
                    originLatitude: viewerOrigin.latitude,
                    originLongitude: viewerOrigin.longitude,
                  ),
                ),
              ),
            ),
            const SizedBox(height: JzSpacing.lg),
          ],
          MemoryPrecisionCard(memory: memory),
          const SizedBox(height: 20),
          MemoryInfoRow(
            icon: Icons.place_outlined,
            label: 'Location',
            value: memory.locationLabel,
          ),
          MemoryInfoRow(
            icon: Icons.near_me_outlined,
            label: 'Range',
            value: memory.distanceLabel,
          ),
          MemoryInfoRow(
            icon: Icons.schedule,
            label: 'Captured',
            value: memory.capturedTimelineLabel,
          ),
          const SizedBox(height: 6),
          NearbyAnchorsCard(
            nearbyAnchors: nearbyAnchorsFor(memory, memories),
            onOpenDetails: (nearbyMemory) => Navigator.pushNamed(
              context,
              AppRoutes.memoryDetails,
              arguments: nearbyMemory.id,
            ),
            onOpenAr: (nearbyMemory) => Navigator.pushNamed(
              context,
              AppRoutes.arViewer,
              arguments: nearbyMemory.id,
            ),
          ),
        ],
      ),
      bottomNavigationBar: MemoryDetailActionBar(
        isPrivate: memory.isPrivate,
        onViewInAr: () => Navigator.pushNamed(
          context,
          AppRoutes.arViewer,
          arguments: memory.id,
        ),
        onTogglePrivacy: () =>
            ref.read(nearbyAnchorsProvider.notifier).togglePrivacy(memory.id),
      ),
    );
  }
}
