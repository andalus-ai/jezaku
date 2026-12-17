package tech.kayys.jezaku.media;

import org.junit.jupiter.api.Test;
import tech.kayys.jezaku.contract.MediaMemorySnapshotContracts.MemoryMediaSnapshotBatchItem;
import tech.kayys.jezaku.media.MediaDtos.MediaLifecycleEventResponse;
import tech.kayys.jezaku.media.MediaDtos.MediaReferenceResponse;
import tech.kayys.jezaku.media.MediaDtos.MediaResponse;
import tech.kayys.jezaku.media.MediaDtos.ModerationEventResponse;
import tech.kayys.jezaku.media.MediaDtos.UploadResponse;

import java.time.Instant;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

class MediaMapperTest {
    private static final Instant CREATED = Instant.parse("2026-12-11T08:00:00Z");
    private static final Instant UPDATED = Instant.parse("2026-12-11T09:00:00Z");

    @Test
    void attachableNeedsActiveStatusAndAMemoryPurpose() {
        assertTrue(MediaMapper.memoryAttachable(media("active", "approved", "memory_photo")));
        assertTrue(MediaMapper.memoryAttachable(media("active", "pending", "anchor_media")));
        assertFalse(MediaMapper.memoryAttachable(media("deleted", "approved", "memory_photo")));
        assertFalse(MediaMapper.memoryAttachable(media("active", "approved", "avatar")));
    }

    @Test
    void publicEligibilityAlsoNeedsApproval() {
        assertTrue(MediaMapper.publicMemoryEligible(media("active", "approved", "memory_photo")));
        assertFalse(MediaMapper.publicMemoryEligible(media("active", "pending", "memory_photo")));
        assertFalse(MediaMapper.publicMemoryEligible(media("active", "rejected", "anchor_media")));
        assertFalse(MediaMapper.publicMemoryEligible(media("active", "approved", "avatar")));
    }

    @Test
    void mediaResponseCopiesTheClientVisibleFieldsAndHidesTheObjectKey() {
        MediaResponse response = MediaMapper.toMediaResponse(media("active", "approved", "memory_photo"));

        assertEquals("media_1", response.mediaId());
        assertEquals("owner_1", response.ownerId());
        assertEquals("a.jpg", response.fileName());
        assertEquals("image/jpeg", response.contentType());
        assertEquals(1234L, response.byteSize());
        assertEquals("sha", response.checksumSha256());
        assertEquals("memory_photo", response.purpose());
        assertEquals(List.of("tag"), response.tags());
        assertEquals("https://cdn/media_1", response.mediaUrl());
        assertEquals("active", response.status());
        assertEquals("approved", response.moderationStatus());
        assertEquals(CREATED, response.createdAt());
        assertEquals(UPDATED, response.updatedAt());
    }

    @Test
    void referenceResponseCarriesAttachabilityFlags() {
        MediaReferenceResponse ok = MediaMapper.toMediaReferenceResponse(media("active", "approved", "memory_photo"));
        assertTrue(ok.memoryAttachable());
        assertTrue(ok.publicMemoryEligible());
        assertEquals("https://cdn/media_1", ok.thumbnailUrl());

        MediaReferenceResponse pending =
                MediaMapper.toMediaReferenceResponse(media("active", "pending", "memory_photo"));
        assertTrue(pending.memoryAttachable());
        assertFalse(pending.publicMemoryEligible());

        MediaReferenceResponse other = MediaMapper.toMediaReferenceResponse(media("active", "approved", "avatar"));
        assertFalse(other.memoryAttachable());
        assertFalse(other.publicMemoryEligible());
    }

    @Test
    void uploadResponseKeepsUploadUrlAndExpiry() {
        UploadRecord upload = new UploadRecord(
                "upload_1", "owner_1", "a.jpg", "image/jpeg", 10L, "sha", "memory_photo", List.of("t"),
                "objects/upload_1", "https://upload/1", "https://cdn/upload_1", "requested", "pending",
                UPDATED, CREATED, UPDATED, null, null);

        UploadResponse response = MediaMapper.toUploadResponse(upload);

        assertEquals("upload_1", response.uploadId());
        assertEquals("https://upload/1", response.uploadUrl());
        assertEquals("https://cdn/upload_1", response.mediaUrl());
        assertEquals("requested", response.status());
        assertEquals("pending", response.moderationStatus());
        assertEquals(UPDATED, response.expiresAt());
        assertEquals(CREATED, response.createdAt());
    }

    @Test
    void videoDurationAndPosterReachEveryClientFacingResponse() {
        MediaRecord clip = new MediaRecord(
                "media_clip", "owner_1", "clip.mp4", "video/mp4", 5_000L, "sha", "anchor_media", List.of(),
                "objects/clip", "https://cdn/clip", "active", "approved", CREATED, UPDATED,
                12_500L, "media_poster");

        MediaResponse response = MediaMapper.toMediaResponse(clip);
        assertEquals(Long.valueOf(12_500L), response.durationMillis());
        assertEquals("media_poster", response.posterMediaId());

        MediaReferenceResponse reference = MediaMapper.toMediaReferenceResponse(clip);
        assertEquals(Long.valueOf(12_500L), reference.durationMillis());
        assertEquals("media_poster", reference.posterMediaId());

        UploadRecord upload = new UploadRecord(
                "upload_clip", "owner_1", "clip.mp4", "video/mp4", 5_000L, "sha", "anchor_media", List.of(),
                "objects/clip", "https://upload/clip", "https://cdn/clip", "requested", "pending",
                UPDATED, CREATED, UPDATED, 12_500L, "media_poster");
        UploadResponse uploadResponse = MediaMapper.toUploadResponse(upload);
        assertEquals(Long.valueOf(12_500L), uploadResponse.durationMillis());
        assertEquals("media_poster", uploadResponse.posterMediaId());
    }

    @Test
    void mediaWithoutVideoMetadataReportsNulls() {
        MediaRecord photo = media("active", "approved", "memory_photo");

        assertNull(MediaMapper.toMediaResponse(photo).durationMillis());
        assertNull(MediaMapper.toMediaResponse(photo).posterMediaId());
        assertNull(MediaMapper.toMediaReferenceResponse(photo).durationMillis());
    }

    @Test
    void completingAnUploadKeepsTheVideoMetadata() {
        UploadRecord upload = new UploadRecord(
                "upload_clip", "owner_1", "clip.mp4", "video/mp4", 5_000L, "sha", "anchor_media", List.of(),
                "objects/clip", "https://upload/clip", "https://cdn/clip", "requested", "pending",
                UPDATED, CREATED, UPDATED, 9_000L, "media_poster");

        UploadRecord completed = upload.withCompletion(6_000L, "sha2", UPDATED);

        assertEquals(Long.valueOf(9_000L), completed.durationMillis());
        assertEquals("media_poster", completed.posterMediaId());
    }

    @Test
    void lifecycleEventMapsToResponseAndSnapshotItem() {
        MediaLifecycleEventRecord event = new MediaLifecycleEventRecord(
                7L, "evt_1", "approved", "media_1", "owner_1", "active", "approved", "memory_photo",
                "https://cdn/media_1", true, true, CREATED);

        MediaLifecycleEventResponse response = MediaMapper.toLifecycleEventResponse(event);
        assertEquals(7L, response.sequence());
        assertEquals("evt_1", response.eventId());
        assertEquals("approved", response.action());
        assertTrue(response.memoryAttachable());
        assertTrue(response.publicMemoryEligible());
        assertEquals(CREATED, response.createdAt());

        MemoryMediaSnapshotBatchItem item = MediaMapper.toMemorySnapshotBatchItem(event);
        assertEquals("media_1", item.mediaId());
        assertEquals("active", item.mediaStatus());
        assertEquals("approved", item.moderationStatus());
        assertEquals(Long.valueOf(7L), item.sequence());
        assertEquals("evt_1", item.eventId());
        assertEquals("approved", item.action());
    }

    @Test
    void moderationEventMapsOneToOne() {
        ModerationEventResponse response = MediaMapper.toModerationEventResponse(new MediaModerationEvent(
                "mod_1", "media_1", "rev_1", "approved", "pending", "active", "looks fine", CREATED));

        assertEquals("mod_1", response.eventId());
        assertEquals("media_1", response.mediaId());
        assertEquals("rev_1", response.reviewerId());
        assertEquals("approved", response.moderationStatus());
        assertEquals("pending", response.previousStatus());
        assertEquals("active", response.nextStatus());
        assertEquals("looks fine", response.reason());
        assertEquals(CREATED, response.createdAt());
    }

    @Test
    void aVideoIsShownThroughItsUsablePoster() {
        MediaRecord video = video("owner_1");
        MediaRecord poster = image("poster_1", "owner_1", "active", "pending");

        assertEquals("https://cdn/poster_1", MediaMapper.thumbnailUrl(video, poster));
        assertEquals("https://cdn/poster_1", MediaMapper.toMediaReferenceResponse(video, poster).thumbnailUrl());
        assertEquals("https://cdn/video_1", MediaMapper.toMediaReferenceResponse(video, poster).mediaUrl());
    }

    @Test
    void aVideoFallsBackToItsOwnUrlWithoutAUsablePoster() {
        MediaRecord video = video("owner_1");

        assertEquals("https://cdn/video_1", MediaMapper.thumbnailUrl(video, null));
        assertEquals("https://cdn/video_1", MediaMapper.thumbnailUrl(video, image("p", "owner_1", "active", "rejected")));
        assertEquals("https://cdn/video_1", MediaMapper.thumbnailUrl(video, image("p", "owner_1", "deleted", "approved")));
        assertEquals("https://cdn/video_1", MediaMapper.thumbnailUrl(video, image("p", "someone_else", "active", "approved")));
        assertEquals("https://cdn/video_1", MediaMapper.thumbnailUrl(video, video("owner_1")));
    }

    @Test
    void aPhotoIsItsOwnThumbnailEvenWithAPosterRecord() {
        MediaRecord photo = image("photo_1", "owner_1", "active", "approved");

        assertEquals("https://cdn/photo_1", MediaMapper.thumbnailUrl(photo, image("p", "owner_1", "active", "approved")));
    }

    private static MediaRecord video(String ownerId) {
        return new MediaRecord(
                "video_1", ownerId, "clip.mp4", "video/mp4", 99L, "sha", "anchor_media", List.of(),
                "objects/video_1", "https://cdn/video_1", "active", "pending", CREATED, UPDATED, 12000L, "poster_1");
    }

    private static MediaRecord image(String mediaId, String ownerId, String status, String moderationStatus) {
        return new MediaRecord(
                mediaId, ownerId, mediaId + ".png", "image/png", 10L, "sha", "anchor_media", List.of(),
                "objects/" + mediaId, "https://cdn/" + mediaId, status, moderationStatus, CREATED, UPDATED, null, null);
    }

    private static MediaRecord media(String status, String moderationStatus, String purpose) {
        return new MediaRecord(
                "media_1", "owner_1", "a.jpg", "image/jpeg", 1234L, "sha", purpose, List.of("tag"),
                "objects/media_1", "https://cdn/media_1", status, moderationStatus, CREATED, UPDATED, null, null);
    }
}
