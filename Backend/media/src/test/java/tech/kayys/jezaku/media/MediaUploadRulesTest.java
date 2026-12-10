package tech.kayys.jezaku.media;

import jakarta.ws.rs.BadRequestException;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.function.Executable;
import tech.kayys.jezaku.media.MediaDtos.MediaReferenceBatchRequest;
import tech.kayys.jezaku.media.MediaDtos.UploadCreateRequest;

import java.util.ArrayList;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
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
        return new UploadCreateRequest(ownerId, fileName, contentType, byteSize, null, purpose, List.of());
    }

    private static void assertMessage(String expected, Executable action) {
        assertEquals(expected, assertThrows(BadRequestException.class, action).getMessage());
    }
}
