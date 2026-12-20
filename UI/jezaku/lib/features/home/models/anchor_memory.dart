import 'dart:typed_data';

import 'package:ar_engine/ar_engine.dart';
import 'package:jejaku/features/home/models/anchor_health.dart';
import 'package:jejaku/features/home/models/frame_audience.dart';
import 'package:jejaku/features/home/models/placement_offset.dart';

part 'anchor_memory/anchor_media.dart';
part 'anchor_memory/format_helpers.dart';
part 'anchor_memory/status_enums.dart';
part 'anchor_memory/capture_metadata.dart';
part 'anchor_memory/local_pose.dart';
part 'anchor_memory/value_parsing.dart';

const _unchanged = Object();

/// The place label for a frame whose place name is not known, such as
/// another person's frame from the memory service. Surfaces that name the
/// place ("Go to ...") must not show it as a name.
const unnamedPlaceLabel = 'Nearby';

class AnchorMemory {
  const AnchorMemory({
    required this.id,
    required this.title,
    required this.caption,
    required this.distanceLabel,
    required this.capturedAgo,
    required this.locationLabel,
    required this.latitude,
    required this.longitude,
    required this.reactions,
    required this.captureMetadata,
    this.mediaAttachment,
    this.capturedAt,
    this.syncStatus = AnchorSyncStatus.synced,
    this.syncReason = AnchorSyncReason.none,
    this.moderationStatus = AnchorModerationStatus.approved,
    this.reportReason,
    this.reportCount = 0,
    bool isPrivate = false,
    FrameAudience? audience,
    this.ownerId,
    this.frameLookId = 'classic',
    this.frameColorValue,
    this.serverMemoryId,
    this.serverFrameLookId,
    this.serverAudience,
    this.serverPlacementOffset,
    this.allowComments = true,
    this.hasArExperience = true,
  }) : audience = audience ??
            (isPrivate ? FrameAudience.private : FrameAudience.public);

  final String id;
  final String title;
  final String caption;
  final String distanceLabel;
  final String capturedAgo;
  final String locationLabel;
  final double latitude;
  final double longitude;
  final int reactions;
  final AnchorCaptureMetadata captureMetadata;
  final AnchorMediaAttachment? mediaAttachment;
  final DateTime? capturedAt;
  final AnchorSyncStatus syncStatus;
  final AnchorSyncReason syncReason;
  final AnchorModerationStatus moderationStatus;
  final String? reportReason;
  final int reportCount;
  /// Who the frame is shared with. `isPrivate` on the constructor and
  /// `copyWith` is a shorthand for private versus public.
  final FrameAudience audience;

  /// The author's user id, or null for frames captured on this device before
  /// the app knows who the user is (they are the viewer's own).
  final String? ownerId;

  /// The frame's look, an id from the frame style catalog.
  final String frameLookId;

  /// ARGB colour the author picked for the frame, or null for the look's own.
  final int? frameColorValue;

  /// The frame's id on the memory service once it was published from this
  /// device; null for frames that were never sent (and for other people's
  /// frames, which are not ours to change).
  final String? serverMemoryId;

  /// The look the service is known to hold for this frame, or null when that
  /// is not known. Compared with [frameLookId] to see whether a look change
  /// still has to be sent.
  final String? serverFrameLookId;

  /// Whether the owner changed the look of a published frame and the service
  /// has not been told yet.
  bool get needsFrameLookSync =>
      serverMemoryId != null && serverFrameLookId != frameLookId;

  /// Who the service is known to share the frame with, or null when that is
  /// not known. Compared with [audience] to see whether a change still has to
  /// be sent.
  final FrameAudience? serverAudience;

  /// Whether the owner changed who a published frame is shared with and the
  /// service has not been told yet.
  bool get needsAudienceSync =>
      serverMemoryId != null && serverAudience != audience;

  /// Where the service holds the frame, as the correction that was applied to
  /// the captured position when it was sent, or null when that is not known
  /// (then no correction is assumed).
  final PlacementOffset? serverPlacementOffset;

  /// The owner's manual correction of where the frame hangs.
  PlacementOffset get placementOffset => PlacementOffset(
        eastMeters: captureMetadata.correctionEastMeters,
        northMeters: captureMetadata.correctionNorthMeters,
        upMeters: captureMetadata.correctionUpMeters,
      );

  /// Whether the owner moved a published frame and the service has not been
  /// told yet.
  bool get needsPlacementSync =>
      serverMemoryId != null &&
      (serverPlacementOffset ?? PlacementOffset.zero) != placementOffset;

  /// Whether everything the service can hold for this frame is up to date.
  bool get isUpToDateOnServer =>
      serverMemoryId != null && !needsAudienceSync && !needsPlacementSync;

  final bool allowComments;
  final bool hasArExperience;

  bool get isPrivate => audience == FrameAudience.private;

  /// What a screen reader announces for this frame's photo, e.g.
  /// `Photo: Old town frame`. Falls back when the title is blank.
  String get photoSemanticLabel {
    final trimmed = title.trim();
    return trimmed.isEmpty ? 'Memory photo' : 'Photo: $trimmed';
  }

  AnchorMemory copyWith({
    String? id,
    String? title,
    String? caption,
    String? distanceLabel,
    String? capturedAgo,
    String? locationLabel,
    double? latitude,
    double? longitude,
    int? reactions,
    AnchorCaptureMetadata? captureMetadata,
    Object? mediaAttachment = _unchanged,
    DateTime? capturedAt,
    AnchorSyncStatus? syncStatus,
    AnchorSyncReason? syncReason,
    AnchorModerationStatus? moderationStatus,
    String? reportReason,
    int? reportCount,
    bool? isPrivate,
    FrameAudience? audience,
    String? ownerId,
    String? frameLookId,
    Object? frameColorValue = _unchanged,
    Object? serverMemoryId = _unchanged,
    Object? serverFrameLookId = _unchanged,
    Object? serverAudience = _unchanged,
    Object? serverPlacementOffset = _unchanged,
    bool? allowComments,
    bool? hasArExperience,
  }) {
    return AnchorMemory(
      id: id ?? this.id,
      title: title ?? this.title,
      caption: caption ?? this.caption,
      distanceLabel: distanceLabel ?? this.distanceLabel,
      capturedAgo: capturedAgo ?? this.capturedAgo,
      locationLabel: locationLabel ?? this.locationLabel,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      reactions: reactions ?? this.reactions,
      captureMetadata: captureMetadata ?? this.captureMetadata,
      mediaAttachment: identical(mediaAttachment, _unchanged)
          ? this.mediaAttachment
          : mediaAttachment as AnchorMediaAttachment?,
      capturedAt: capturedAt ?? this.capturedAt,
      syncStatus: syncStatus ?? this.syncStatus,
      syncReason: syncReason ?? this.syncReason,
      moderationStatus: moderationStatus ?? this.moderationStatus,
      reportReason: reportReason ?? this.reportReason,
      reportCount: reportCount ?? this.reportCount,
      audience: audience ??
          (isPrivate == null
              ? this.audience
              : (isPrivate ? FrameAudience.private : FrameAudience.public)),
      ownerId: ownerId ?? this.ownerId,
      frameLookId: frameLookId ?? this.frameLookId,
      frameColorValue: identical(frameColorValue, _unchanged)
          ? this.frameColorValue
          : frameColorValue as int?,
      serverMemoryId: identical(serverMemoryId, _unchanged)
          ? this.serverMemoryId
          : serverMemoryId as String?,
      serverFrameLookId: identical(serverFrameLookId, _unchanged)
          ? this.serverFrameLookId
          : serverFrameLookId as String?,
      serverAudience: identical(serverAudience, _unchanged)
          ? this.serverAudience
          : serverAudience as FrameAudience?,
      serverPlacementOffset: identical(serverPlacementOffset, _unchanged)
          ? this.serverPlacementOffset
          : serverPlacementOffset as PlacementOffset?,
      allowComments: allowComments ?? this.allowComments,
      hasArExperience: hasArExperience ?? this.hasArExperience,
    );
  }

  String get capturedTimelineLabel {
    final timestamp = capturedAt;
    if (timestamp == null) {
      return capturedAgo;
    }
    return '$capturedAgo at ${_formatCaptureTime(timestamp)}';
  }

  bool get needsCalibrationReview {
    return captureMetadata.needsCalibration &&
        !captureMetadata.hasManualCorrection;
  }

  AnchorHealth get health {
    if (needsCalibrationReview) {
      return AnchorHealth.needsCalibration;
    }
    if (captureMetadata.hasManualCorrection) {
      return AnchorHealth.calibrated;
    }
    return captureMetadata.health;
  }

  /// English label, kept for diagnostics and exported text. UI uses
  /// `health.label(l10n)` from `anchor_health_text.dart`.
  String get anchorHealthLabel => health.englishLabel;

  String get syncStatusLabel {
    return switch (syncStatus) {
      AnchorSyncStatus.synced => 'Synced',
      AnchorSyncStatus.uploading when syncReason.isUpdate =>
        'Updating metadata',
      AnchorSyncStatus.uploading => 'Uploading',
      AnchorSyncStatus.queued when syncReason.isUpdate =>
        'Queued update',
      AnchorSyncStatus.queued => 'Queued upload',
      AnchorSyncStatus.failed when syncReason.isUpdate =>
        'Update failed',
      AnchorSyncStatus.failed => 'Upload failed',
    };
  }

  String get reportCountLabel {
    return '$reportCount report${reportCount == 1 ? '' : 's'}';
  }

  bool get hasMediaAttachment => mediaAttachment != null;

  bool get hasUploadableMediaPayload =>
      mediaAttachment?.hasUploadablePayload ?? false;

  bool matchesMediaQuery(String query) {
    return mediaAttachment?.matchesQuery(query) ?? false;
  }
}
