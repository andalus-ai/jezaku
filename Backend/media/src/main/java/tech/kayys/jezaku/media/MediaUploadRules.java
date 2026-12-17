package tech.kayys.jezaku.media;

import jakarta.ws.rs.BadRequestException;
import tech.kayys.jezaku.media.MediaDtos.MediaReferenceBatchRequest;
import tech.kayys.jezaku.media.MediaDtos.UploadCreateRequest;

import java.util.List;
import java.util.Locale;
import java.util.Set;

import static tech.kayys.jezaku.validation.RequestParams.normalizeBoundedLong;
import static tech.kayys.jezaku.validation.TextParams.normalizeUniqueStrings;
import static tech.kayys.jezaku.validation.TextParams.requireChoice;
import static tech.kayys.jezaku.validation.TextParams.requireText;

/**
 * Stateless request rules for media uploads and reference batches: allowed
 * content types and purposes, size bounds, file-name sanitising, and batch
 * limits. Kept out of {@link MediaService} so they can be unit-tested without
 * Quarkus.
 */
final class MediaUploadRules {
    static final long MAX_UPLOAD_BYTES = 100L * 1024L * 1024L;
    private static final int MAX_REFERENCE_BATCH_SIZE = 100;

    /** Hard ceiling for a published video, in milliseconds (product decision: 30-60 s). */
    static final long MAX_VIDEO_DURATION_MILLIS = 60_000L;
    static final String VIDEO_CONTENT_TYPE = "video/mp4";
    static final int MAX_MEDIA_ID_LENGTH = 128;
    /** Image types that can serve as a video's poster frame. */
    static final Set<String> POSTER_CONTENT_TYPES = Set.of(
            "image/jpeg",
            "image/png",
            "image/webp",
            "image/heic");
    static final Set<String> CONTENT_TYPES = Set.of(
            "image/jpeg",
            "image/png",
            "image/webp",
            "image/heic",
            "video/mp4",
            "application/pdf");
    static final Set<String> PURPOSES = Set.of(
            "memory_photo",
            "avatar",
            "event_cover",
            "anchor_media",
            "merchant_evidence");

    private MediaUploadRules() {
    }

    static void validateUploadCreate(UploadCreateRequest request) {
        if (request == null) {
            throw new BadRequestException("Request body is required");
        }
        requireText(request.ownerId(), "ownerId");
        normalizeFileName(request.fileName());
        requireChoice(request.contentType(), CONTENT_TYPES, "contentType");
        requireChoice(request.purpose(), PURPOSES, "purpose");
        normalizeBoundedLong(request.byteSize(), 1L, MAX_UPLOAD_BYTES, "byteSize");
        boolean video = VIDEO_CONTENT_TYPE.equals(request.contentType().trim().toLowerCase(Locale.ROOT));
        if (request.durationMillis() != null) {
            if (!video) {
                throw new BadRequestException("durationMillis is only valid for video uploads");
            }
            normalizeBoundedLong(request.durationMillis(), 1L, MAX_VIDEO_DURATION_MILLIS, "durationMillis");
        }
        if (normalizePosterMediaId(request.posterMediaId()) != null && !video) {
            throw new BadRequestException("posterMediaId is only valid for video uploads");
        }
    }

    /** The poster media id trimmed, or null when none was given. */
    static String normalizePosterMediaId(String value) {
        if (value == null || value.isBlank()) {
            return null;
        }
        String trimmed = value.trim();
        if (trimmed.length() > MAX_MEDIA_ID_LENGTH) {
            throw new BadRequestException(
                    "posterMediaId must be " + MAX_MEDIA_ID_LENGTH + " characters or fewer");
        }
        return trimmed;
    }

    /**
     * A poster must be an active image the same owner uploaded. A missing item
     * and someone else's item get the same answer so the check does not reveal
     * which media ids exist.
     */
    static void requireUsablePoster(MediaRecord poster, String ownerId) {
        if (!isUsablePoster(poster, ownerId)) {
            throw new BadRequestException("posterMediaId must be one of your active images");
        }
    }

    /** True when {@code poster} is an active, non-rejected image owned by {@code ownerId}. */
    static boolean isUsablePoster(MediaRecord poster, String ownerId) {
        return poster != null
                && poster.ownerId().equals(ownerId)
                && MediaMapper.STATUS_ACTIVE.equals(poster.status())
                && !"rejected".equals(poster.moderationStatus())
                && POSTER_CONTENT_TYPES.contains(poster.contentType());
    }

    static List<String> normalizeReferenceMediaIds(MediaReferenceBatchRequest request) {
        if (request == null) {
            throw new BadRequestException("Request body is required");
        }
        List<String> mediaIds = normalizeUniqueStrings(request.mediaIds());
        if (mediaIds.isEmpty()) {
            throw new BadRequestException("mediaIds is required");
        }
        if (mediaIds.size() > MAX_REFERENCE_BATCH_SIZE) {
            throw new BadRequestException("mediaIds must contain 100 items or fewer");
        }
        return mediaIds;
    }

    static String normalizeFileName(String value) {
        String normalized = requireText(value, "fileName")
                .replace('\\', '/');
        int slash = normalized.lastIndexOf('/');
        if (slash >= 0) {
            normalized = normalized.substring(slash + 1);
        }
        normalized = normalized.replaceAll("[^A-Za-z0-9._-]", "_");
        if (normalized.isBlank() || ".".equals(normalized) || "..".equals(normalized)) {
            throw new BadRequestException("fileName is required");
        }
        return normalized;
    }
}
