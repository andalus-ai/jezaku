package tech.kayys.jezaku.discovery;

import java.time.Instant;

/** A user's latest signal on a discovered item; sending feedback again replaces the action and keeps createdAt. */
record FeedbackRecord(
        String userId,
        String targetType,
        String targetId,
        String action,
        Instant createdAt,
        Instant updatedAt) {
}
