package tech.kayys.jezaku.engagement;

import java.time.Instant;

/** A user's bookmark of a target; bookmarking again keeps {@code createdAt}. */
record BookmarkRecord(
        String userId,
        String targetType,
        String targetId,
        Instant createdAt,
        Instant updatedAt) {
}
