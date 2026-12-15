package tech.kayys.jezaku.media;

import java.util.Collection;
import java.util.Comparator;
import java.util.List;

import static tech.kayys.jezaku.taxonomy.JezakuWorkflowChoices.MEDIA_MODERATION_STATUSES;
import static tech.kayys.jezaku.validation.RequestParams.normalizeBoundedInt;
import static tech.kayys.jezaku.validation.TextParams.requireChoice;

/**
 * Stateless rules for the moderation queue an operator works through: which
 * media is listed, in which order, and how the query parameters are read.
 * Kept out of {@link MediaService} so it can be unit-tested without Quarkus.
 */
final class MediaModerationQueue {
    static final String DEFAULT_MODERATION_STATUS = "pending";
    static final int DEFAULT_LIMIT = 50;
    static final int MAX_LIMIT = 100;
    private static final String STATUS_DELETED = "deleted";

    private MediaModerationQueue() {
    }

    /** The requested moderation status, `pending` when none was given. */
    static String normalizeModerationStatus(String value) {
        if (value == null || value.isBlank()) {
            return DEFAULT_MODERATION_STATUS;
        }
        return requireChoice(value, MEDIA_MODERATION_STATUSES, "moderationStatus");
    }

    /** The requested content type or null for all types. */
    static String normalizeContentType(String value) {
        if (value == null || value.isBlank()) {
            return null;
        }
        return requireChoice(value, MediaUploadRules.CONTENT_TYPES, "contentType");
    }

    /** The requested purpose or null for all purposes. */
    static String normalizePurpose(String value) {
        if (value == null || value.isBlank()) {
            return null;
        }
        return requireChoice(value, MediaUploadRules.PURPOSES, "purpose");
    }

    static int normalizeLimit(Integer value) {
        return normalizeBoundedInt(value, DEFAULT_LIMIT, 1, MAX_LIMIT, "limit");
    }

    /**
     * Media that matches the filters, deleted media excluded. Pending items
     * come oldest first so the queue is worked in the order people uploaded;
     * everything else comes newest first, which is what an operator looking
     * back at past decisions wants.
     */
    static List<MediaRecord> select(
            Collection<MediaRecord> all,
            String moderationStatus,
            String contentType,
            String purpose) {
        Comparator<MediaRecord> order = Comparator.comparing(MediaRecord::createdAt)
                .thenComparing(MediaRecord::mediaId);
        if (!DEFAULT_MODERATION_STATUS.equals(moderationStatus)) {
            order = order.reversed();
        }
        return all.stream()
                .filter(record -> !STATUS_DELETED.equals(record.status()))
                .filter(record -> moderationStatus.equals(record.moderationStatus()))
                .filter(record -> contentType == null || contentType.equals(record.contentType()))
                .filter(record -> purpose == null || purpose.equals(record.purpose()))
                .sorted(order)
                .toList();
    }
}
