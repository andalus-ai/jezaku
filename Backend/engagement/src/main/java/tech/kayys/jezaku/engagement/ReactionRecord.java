package tech.kayys.jezaku.engagement;

import java.time.Instant;

/** A user's single reaction to a target; reacting again replaces it and keeps {@code createdAt}. */
record ReactionRecord(
        String userId,
        String targetType,
        String targetId,
        String reaction,
        Instant createdAt,
        Instant updatedAt) {
}
