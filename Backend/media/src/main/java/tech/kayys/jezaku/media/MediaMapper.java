package tech.kayys.jezaku.media;

import tech.kayys.jezaku.contract.MediaMemorySnapshotContracts.MemoryMediaSnapshotBatchItem;
import tech.kayys.jezaku.media.MediaDtos.MediaLifecycleEventResponse;
import tech.kayys.jezaku.media.MediaDtos.MediaReferenceResponse;
import tech.kayys.jezaku.media.MediaDtos.MediaResponse;
import tech.kayys.jezaku.media.MediaDtos.ModerationEventResponse;
import tech.kayys.jezaku.media.MediaDtos.UploadResponse;

import java.util.Set;

/**
 * Pure mapping from stored media records to API responses, and the rules that
 * decide whether a media item can be attached to a memory. Stateless so it can
 * be unit-tested without Quarkus.
 */
final class MediaMapper {
    static final String STATUS_ACTIVE = "active";
    static final String MODERATION_APPROVED = "approved";
    static final Set<String> MEMORY_REFERENCE_PURPOSES = Set.of("memory_photo", "anchor_media");

    private MediaMapper() {
    }

    static UploadResponse toUploadResponse(UploadRecord upload) {
        return new UploadResponse(
                upload.uploadId(),
                upload.ownerId(),
                upload.fileName(),
                upload.contentType(),
                upload.byteSize(),
                upload.checksumSha256(),
                upload.purpose(),
                upload.tags(),
                upload.uploadUrl(),
                upload.mediaUrl(),
                upload.status(),
                upload.moderationStatus(),
                upload.expiresAt(),
                upload.createdAt(),
                upload.updatedAt(),
                upload.durationMillis(),
                upload.posterMediaId());
    }

    static MediaResponse toMediaResponse(MediaRecord record) {
        return new MediaResponse(
                record.mediaId(),
                record.ownerId(),
                record.fileName(),
                record.contentType(),
                record.byteSize(),
                record.checksumSha256(),
                record.purpose(),
                record.tags(),
                record.mediaUrl(),
                record.status(),
                record.moderationStatus(),
                record.createdAt(),
                record.updatedAt(),
                record.durationMillis(),
                record.posterMediaId());
    }

    static MediaReferenceResponse toMediaReferenceResponse(MediaRecord record) {
        return toMediaReferenceResponse(record, null);
    }

    /**
     * {@code poster} is the record named by {@code record.posterMediaId()}, or null when there is none or it
     * could not be found.
     */
    static MediaReferenceResponse toMediaReferenceResponse(MediaRecord record, MediaRecord poster) {
        boolean memoryAttachable = memoryAttachable(record);
        return new MediaReferenceResponse(
                record.mediaId(),
                record.ownerId(),
                record.mediaUrl(),
                thumbnailUrl(record, poster),
                record.status(),
                record.moderationStatus(),
                record.purpose(),
                record.contentType(),
                memoryAttachable,
                memoryAttachable && MODERATION_APPROVED.equals(record.moderationStatus()),
                record.updatedAt(),
                record.durationMillis(),
                record.posterMediaId());
    }

    static MediaLifecycleEventResponse toLifecycleEventResponse(MediaLifecycleEventRecord event) {
        return new MediaLifecycleEventResponse(
                event.sequence(),
                event.eventId(),
                event.action(),
                event.mediaId(),
                event.ownerId(),
                event.mediaStatus(),
                event.moderationStatus(),
                event.purpose(),
                event.mediaUrl(),
                event.memoryAttachable(),
                event.publicMemoryEligible(),
                event.createdAt());
    }

    static MemoryMediaSnapshotBatchItem toMemorySnapshotBatchItem(MediaLifecycleEventRecord event) {
        return new MemoryMediaSnapshotBatchItem(
                event.mediaId(),
                event.mediaStatus(),
                event.moderationStatus(),
                event.sequence(),
                event.eventId(),
                event.action());
    }

    static boolean memoryAttachable(MediaRecord record) {
        return STATUS_ACTIVE.equals(record.status()) && MEMORY_REFERENCE_PURPOSES.contains(record.purpose());
    }

    static boolean publicMemoryEligible(MediaRecord record) {
        return memoryAttachable(record) && MODERATION_APPROVED.equals(record.moderationStatus());
    }

    /**
     * What other people's apps load as the picture for this media. A photo is its own thumbnail. A video is
     * shown through its poster image, so the video file is never handed out as an image; with no usable
     * poster it falls back to the media's own URL, as before.
     */
    static String thumbnailUrl(MediaRecord record, MediaRecord poster) {
        boolean video = record.contentType() != null && record.contentType().startsWith("video/");
        if (video && MediaUploadRules.isUsablePoster(poster, record.ownerId())) {
            return poster.mediaUrl();
        }
        return record.mediaUrl();
    }

    static ModerationEventResponse toModerationEventResponse(MediaModerationEvent event) {
        return new ModerationEventResponse(
                event.eventId(),
                event.mediaId(),
                event.reviewerId(),
                event.moderationStatus(),
                event.previousStatus(),
                event.nextStatus(),
                event.reason(),
                event.createdAt());
    }
}
