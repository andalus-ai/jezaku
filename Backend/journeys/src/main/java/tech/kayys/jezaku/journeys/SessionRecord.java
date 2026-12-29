package tech.kayys.jezaku.journeys;

import java.time.Instant;
import java.util.Map;

/** One user's run through a journey, with the checkpoints completed so far and when each was completed. */
record SessionRecord(
        String sessionId,
        String journeyId,
        String userId,
        String status,
        Map<String, Instant> completedCheckpoints,
        Instant startedAt,
        Instant updatedAt,
        Instant completedAt) {
}
