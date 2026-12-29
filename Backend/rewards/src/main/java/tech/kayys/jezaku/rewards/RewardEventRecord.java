package tech.kayys.jezaku.rewards;

import java.time.Instant;

/** One XP-earning event. A user earns each (action, source type, source id) combination at most once. */
record RewardEventRecord(
        String eventId,
        String userId,
        String action,
        String sourceType,
        String sourceId,
        int xpAwarded,
        Instant occurredAt,
        Instant createdAt) {
    RewardEventRecord withXpAwarded(int xpAwarded) {
        return new RewardEventRecord(eventId, userId, action, sourceType, sourceId, xpAwarded, occurredAt, createdAt);
    }
}
