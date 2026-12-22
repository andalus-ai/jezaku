import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing, JzTextField;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jejaku/features/camera/services/capture_fix_improvement.dart';
import 'package:jejaku/features/camera/states/capture_session_provider.dart';
import 'package:jejaku/features/home/models/frame_audience.dart';
import 'package:jejaku/features/publish/presentation/publish_presentation.dart';
import 'package:jejaku/features/publish/services/capture_publisher.dart';
import 'package:jejaku/features/publish/widgets/publish_location_needed_card.dart';
import 'package:jejaku/features/publish/widgets/frame_audience_selector.dart';
import 'package:jejaku/features/publish/widgets/publish_capture_preview.dart';
import 'package:jejaku/features/publish/widgets/publish_metadata_card.dart';
import 'package:jejaku/features/publish/widgets/publish_wall_link_panel.dart';
import 'package:jejaku/features/settings/states/settings_providers.dart';
import 'package:jejaku/features/virtual_wall/states/wall_providers.dart';
import 'package:jejaku/l10n/l10n.dart';

/// The form that turns a fresh capture into a queued memory: caption, anchor
/// radius, virtual walls, audience, comments and the capture metadata review.
///
/// The screen owns the form state and the publish call; the cards live in
/// `widgets/` and the labels and review rules in
/// `presentation/publish_presentation.dart`.
class PublishScreen extends ConsumerStatefulWidget {
  const PublishScreen({super.key});

  @override
  ConsumerState<PublishScreen> createState() => _PublishScreenState();
}

class _PublishScreenState extends ConsumerState<PublishScreen> {
  final TextEditingController _captionController = TextEditingController();
  double _radius = 30;
  bool _improvingFix = false;
  FrameAudience _audience = FrameAudience.public;
  bool _allowComments = true;
  bool _acceptedPlacementReview = false;
  bool _acceptedRecordingQualityReview = false;
  final _selectedWallIds = <String>{};

  @override
  void initState() {
    super.initState();
    final captureSession = ref.read(captureSessionProvider);
    final settings = ref.read(appSettingsProvider);
    _radius = captureSession.anchorRadiusMeters;
    _audience = settings.privateByDefault
        ? FrameAudience.private
        : FrameAudience.public;
    _allowComments = settings.commentsEnabledByDefault;
  }

  @override
  Widget build(BuildContext context) {
    final captureSession = ref.watch(captureSessionProvider);
    final captureSnapshot = captureSession.activeSnapshot;
    final action = publishActionFor(
      snapshot: captureSnapshot,
      hasRecordingQualityWarning:
          captureSession.recordingDraft?.recordingQualityWarningLabel != null,
      acceptedPlacementReview: _acceptedPlacementReview,
      acceptedRecordingQualityReview: _acceptedRecordingQualityReview,
    );
    final walls = ref.watch(arWallsProvider);
    final blocker = publishBlockerFor(
      snapshot: captureSnapshot,
      requireDeviceLocation: ref.watch(requireDeviceLocationToPublishProvider),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Publish Memory'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          JzSpacing.lg,
          JzSpacing.lg,
          JzSpacing.lg,
          112,
        ),
        children: [
          if (blocker == PublishBlocker.noDeviceLocation) ...[
            const PublishLocationNeededCard(),
            const SizedBox(height: JzSpacing.lg),
          ],
          PublishCapturePreview(
            captureSession: captureSession,
            recordingQualityReviewAccepted: _acceptedRecordingQualityReview,
          ),
          const SizedBox(height: JzSpacing.lg),
          JzTextField(
            key: const ValueKey('publish_caption_field'),
            controller: _captionController,
            maxLines: 3,
            label: 'Caption',
          ),
          const SizedBox(height: 20),
          Text(
            'Anchor radius: ${_radius.round()} m',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Slider(
            min: 5,
            max: 100,
            divisions: 19,
            value: _radius,
            label: '${_radius.round()} m',
            onChanged: (value) => setState(() => _radius = value),
          ),
          if (walls.isNotEmpty) ...[
            const SizedBox(height: JzSpacing.md),
            PublishWallLinkPanel(
              walls: walls,
              selectedWallIds: _selectedWallIds,
              onToggleWall: _toggleWall,
            ),
          ],
          const SizedBox(height: JzSpacing.md),
          FrameAudienceSelector(
            key: const ValueKey('publish_audience_selector'),
            selected: _audience,
            onChanged: (value) => setState(() => _audience = value),
          ),
          SwitchListTile(
            key: const ValueKey('allow_comments_switch'),
            title: const Text('Allow comments'),
            value: _allowComments,
            onChanged: (value) => setState(() => _allowComments = value),
          ),
          const SizedBox(height: JzSpacing.md),
          PublishMetadataCard(
            captureSession: captureSession,
            snapshot: captureSnapshot,
            radiusMeters: _radius,
            acceptedPlacementReview: _acceptedPlacementReview,
            acceptedRecordingQualityReview: _acceptedRecordingQualityReview,
            onImproveFix: _improveLocationFix,
            onAcceptPlacementReview: () {
              setState(() => _acceptedPlacementReview = true);
            },
            onAcceptRecordingQualityReview: () {
              setState(() => _acceptedRecordingQualityReview = true);
            },
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(JzSpacing.lg),
        child: FilledButton.icon(
          onPressed: blocker != null
              ? null
              : switch (action) {
                  PublishAction.reviewPlacement => _requestPlacementReview,
                  PublishAction.reviewRecording =>
                    _requestRecordingQualityReview,
                  PublishAction.publishAnyway ||
                  PublishAction.publish =>
                    _publish,
                },
          icon: Icon(blocker != null ? Icons.location_off : action.icon),
          label: Text(
            blocker != null
                ? context.l10n.publishNeedsLocationButton
                : action.label,
          ),
        ),
      ),
    );
  }

  /// Reads the GPS again; the stored accuracy only changes when the device
  /// reports a better fix at the same place.
  Future<void> _improveLocationFix() async {
    if (_improvingFix) {
      return;
    }
    _improvingFix = true;
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..clearSnackBars()
      ..showSnackBar(
        const SnackBar(content: Text('Reading GPS for a few seconds...')),
      );
    final outcome = await ref
        .read(captureSessionProvider.notifier)
        .improveStagedLocationFix();
    _improvingFix = false;
    if (!mounted) {
      return;
    }
    if (outcome == FixImprovementOutcome.improved) {
      // The placement review was about the old, weaker fix.
      setState(() => _acceptedPlacementReview = false);
    }
    messenger
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(
            fixImprovementMessage(
              outcome,
              accuracyMeters: ref
                  .read(captureSessionProvider)
                  .activeSnapshot
                  .gpsAccuracyMeters,
            ),
          ),
        ),
      );
  }

  void _requestPlacementReview() {
    final captureSession = ref.read(captureSessionProvider);
    final captureSnapshot = captureSession.activeSnapshot;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(placementReviewMessage(captureSnapshot))),
    );
  }

  void _requestRecordingQualityReview() {
    final recordingDraft = ref.read(captureSessionProvider).recordingDraft;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(recordingQualityReviewMessage(recordingDraft))),
    );
  }

  void _toggleWall(String wallId, bool selected) {
    setState(() {
      if (selected) {
        _selectedWallIds.add(wallId);
      } else {
        _selectedWallIds.remove(wallId);
      }
    });
  }

  void _publish() {
    final settings = ref.read(appSettingsProvider);
    final memory = publishCapturedMemory(
      ref,
      CapturePublishOptions(
        caption: _captionController.text,
        radiusMeters: _radius,
        gpsAccuracyMeters:
            ref.read(captureSessionProvider).activeSnapshot.gpsAccuracyMeters,
        audience: _audience,
        allowComments: _allowComments,
        frameLookId: settings.defaultFrameLookId,
        frameColorValue: settings.defaultFrameColorValue,
        wallIds: _selectedWallIds.toList(growable: false),
        recordingQualityReviewed: _acceptedRecordingQualityReview,
      ),
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          publishQueuedMessage(linkedWallCount: _selectedWallIds.length),
        ),
      ),
    );
    Navigator.pop(context, memory.id);
  }

  @override
  void dispose() {
    _captionController.dispose();
    super.dispose();
  }
}
