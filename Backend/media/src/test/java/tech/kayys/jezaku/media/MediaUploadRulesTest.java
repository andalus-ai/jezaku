package tech.kayys.jezaku.media;

import jakarta.ws.rs.BadRequestException;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.function.Executable;
import tech.kayys.jezaku.media.MediaDtos.MediaReferenceBatchRequest;
import tech.kayys.jezaku.media.MediaDtos.UploadCreateRequest;

import java.time.Instant;
import java.util.ArrayList;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertDoesNotThrow;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;

class MediaUploadRulesTest {
    @Test
    void aValidUploadRequestPasses() {
        MediaUploadRules.validateUploadCreate(upload("user_1", "photo.jpg", "image/jpeg", "memory_photo", 1024L));
        MediaUploadRules.validateUploadCreate(
                upload("user_1", "photo.jpg", " IMAGE/PNG ", "Avatar", MediaUploadRules.MAX_UPLOAD_BYTES));
    }

    @Test
    void uploadRequestsAreRejectedForEachInvalidField() {
        assertMessage("Request body is required", () -> MediaUploadRules.validateUploadCreate(null));
        assertMessage("ownerId is required",
                () -> MediaUploadRules.validateUploadCreate(upload(" ", "a.jpg", "image/jpeg", "avatar", 1L)));
        assertMessage("fileName is required",
                () -> MediaUploadRules.validateUploadCreate(upload("u", null, "image/jpeg", "avatar", 1L)));
        assertMessage("contentType is not supported",
                () -> MediaUploadRules.validateUploadCreate(upload("u", "a.exe", "application/x-msdownload", "avatar", 1L)));
        assertMessage("purpose is not supported",
                () -> MediaUploadRules.validateUploadCreate(upload("u", "a.jpg", "image/jpeg", "ads", 1L)));
        assertMessage("byteSize must be between 1 and " + MediaUploadRules.MAX_UPLOAD_BYTES,
                () -> MediaUploadRules.validateUploadCreate(upload("u", "a.jpg", "image/jpeg", "avatar", 0L)));
        assertMessage("byteSize must be between 1 and " + MediaUploadRules.MAX_UPLOAD_BYTES,
                () -> MediaUploadRules.validateUploadCreate(
                        upload("u", "a.jpg", "image/jpeg", "avatar", MediaUploadRules.MAX_UPLOAD_BYTES + 1)));
    }

    @Test
    void fileNamesLoseTheirPathAndUnsafeCharacters() {
        assertEquals("photo.jpg", MediaUploadRules.normalizeFileName("photo.jpg"));
        assertEquals("passwd", MediaUploadRules.normalizeFileName("../../etc/passwd"));
        assertEquals("photo_1.JPG", MediaUploadRules.normalizeFileName("C:\\Users\\me\\photo 1.JPG"));
        assertEquals("fot_.png", MediaUploadRules.normalizeFileName("fotó.png"));
        assertEquals("a-b_c.txt", MediaUploadRules.normalizeFileName("  a-b_c.txt  "));
    }

    @Test
    void emptyOrDotOnlyFileNamesAreRejected() {
        assertMessage("fileName is required", () -> MediaUploadRules.normalizeFileName(null));
        assertMessage("fileName is required", () -> MediaUploadRules.normalizeFileName("   "));
        assertMessage("fileName is required", () -> MediaUploadRules.normalizeFileName(".."));
        assertMessage("fileName is required", () -> MediaUploadRules.normalizeFileName("."));
        assertMessage("fileName is required", () -> MediaUploadRules.normalizeFileName("folder/"));
    }

    @Test
    void referenceBatchesAreTrimmedDeduplicatedAndBounded() {
        assertEquals(
                List.of("m1", "m2"),
                MediaUploadRules.normalizeReferenceMediaIds(
                        new MediaReferenceBatchRequest(List.of(" m1 ", "m2", "m1", " "))));

        assertMessage("Request body is required", () -> MediaUploadRules.normalizeReferenceMediaIds(null));
        assertMessage("mediaIds is required",
                () -> MediaUploadRules.normalizeReferenceMediaIds(new MediaReferenceBatchRequest(List.of())));
        assertMessage("mediaIds is required",
                () -> MediaUploadRules.normalizeReferenceMediaIds(new MediaReferenceBatchRequest(null)));

        assertEquals(100, MediaUploadRules.normalizeReferenceMediaIds(batchOf(100)).size());
        assertMessage("mediaIds must contain 100 items or fewer",
                () -> MediaUploadRules.normalizeReferenceMediaIds(batchOf(101)));
    }

    @Test
    void videoDurationIsOptionalAndBoundedByTheHardCeiling() {
        assertDoesNotThrow(() -> MediaUploadRules.validateUploadCreate(video(null, null)));
        assertDoesNotThrow(() -> MediaUploadRules.validateUploadCreate(video(1L, null)));
        assertDoesNotThrow(() -> MediaUploadRules.validateUploadCreate(
                video(MediaUploadRules.MAX_VIDEO_DURATION_MILLIS, null)));

        String message = "durationMillis must be between 1 and " + MediaUploadRules.MAX_VIDEO_DURATION_MILLIS;
        assertMessage(message, () -> MediaUploadRules.validateUploadCreate(video(0L, null)));
        assertMessage(message, () -> MediaUploadRules.validateUploadCreate(video(-5L, null)));
        assertMessage(message, () -> MediaUploadRules.validateUploadCreate(
                video(MediaUploadRules.MAX_VIDEO_DURATION_MILLIS + 1, null)));
    }

    @Test
    void durationAndPosterAreOnlyAllowedOnVideo() {
        assertMessage("durationMillis is only valid for video uploads",
                () -> MediaUploadRules.validateUploadCreate(withExtras("image/jpeg", 5_000L, null)));
        assertMessage("posterMediaId is only valid for video uploads",
                () -> MediaUploadRules.validateUploadCreate(withExtras("image/jpeg", null, "media_1")));
        assertDoesNotThrow(() -> MediaUploadRules.validateUploadCreate(withExtras("image/jpeg", null, "  ")));
        assertDoesNotThrow(() -> MediaUploadRules.validateUploadCreate(withExtras(" VIDEO/MP4 ", 5_000L, "media_1")));
    }

    @Test
    void posterIdIsTrimmedAndBounded() {
        assertNull(MediaUploadRules.normalizePosterMediaId(null));
        assertNull(MediaUploadRules.normalizePosterMediaId("   "));
        assertEquals("media_1", MediaUploadRules.normalizePosterMediaId("  media_1 "));
        assertEquals("a".repeat(128), MediaUploadRules.normalizePosterMediaId("a".repeat(128)));
        assertMessage("posterMediaId must be 128 characters or fewer",
                () -> MediaUploadRules.normalizePosterMediaId("a".repeat(129)));
    }

    @Test
    void aPosterMustBeAnActiveImageOfTheSameOwner() {
        assertDoesNotThrow(() -> MediaUploadRules.requireUsablePoster(poster("user_1", "image/webp", "active", "pending"), "user_1"));
        assertDoesNotThrow(() -> MediaUploadRules.requireUsablePoster(poster("user_1", "image/jpeg", "active", "approved"), "user_1"));

        String message = "posterMediaId must be one of your active images";
        assertMessage(message, () -> MediaUploadRules.requireUsablePoster(null, "user_1"));
        assertMessage(message, () -> MediaUploadRules.requireUsablePoster(poster("user_2", "image/jpeg", "active", "approved"), "user_1"));
        assertMessage(message, () -> MediaUploadRules.requireUsablePoster(poster("user_1", "video/mp4", "active", "approved"), "user_1"));
        assertMessage(message, () -> MediaUploadRules.requireUsablePoster(poster("user_1", "application/pdf", "active", "approved"), "user_1"));
        assertMessage(message, () -> MediaUploadRules.requireUsablePoster(poster("user_1", "image/jpeg", "deleted", "approved"), "user_1"));
        assertMessage(message, () -> MediaUploadRules.requireUsablePoster(poster("user_1", "image/jpeg", "active", "rejected"), "user_1"));
    }

    private static UploadCreateRequest video(Long durationMillis, String posterMediaId) {
        return withExtras("video/mp4", durationMillis, posterMediaId);
    }

    private static UploadCreateRequest withExtras(String contentType, Long durationMillis, String posterMediaId) {
        return new UploadCreateRequest(
                "user_1", "clip.mp4", contentType, 1024L, null, "anchor_media", List.of(),
                durationMillis, posterMediaId);
    }

    private static MediaRecord poster(String ownerId, String contentType, String status, String moderation) {
        Instant now = Instant.parse("2026-12-15T00:00:00Z");
        return new MediaRecord(
                "media_poster", ownerId, "poster.jpg", contentType, 100L, "sha", "anchor_media", List.of(),
                "objects/poster", "https://cdn/poster", status, moderation, now, now, null, null);
    }

    private static MediaReferenceBatchRequest batchOf(int count) {
        List<String> ids = new ArrayList<>();
        for (int i = 0; i < count; i++) {
            ids.add("media_" + i);
        }
        return new MediaReferenceBatchRequest(ids);
    }

    private static UploadCreateRequest upload(
            String ownerId,
            String fileName,
            String contentType,
            String purpose,
            long byteSize) {
        return new UploadCreateRequest(ownerId, fileName, contentType, byteSize, null, purpose, List.of(), null, null);
    }

    private static void assertMessage(String expected, Executable action) {
        assertEquals(expected, assertThrows(BadRequestException.class, action).getMessage());
    }
}
