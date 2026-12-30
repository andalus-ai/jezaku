package tech.kayys.jezaku.engagement;

import java.time.Instant;

/** A comment; {@code status} is {@code active} or {@code deleted}. Deleted comments are kept but never shown. */
record CommentRecord(
        String commentId,
        String userId,
        String targetType,
        String targetId,
        String body,
        String status,
        Instant createdAt,
        Instant updatedAt) {
}
