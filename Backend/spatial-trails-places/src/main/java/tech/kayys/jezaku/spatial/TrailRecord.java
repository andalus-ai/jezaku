package tech.kayys.jezaku.spatial;

import java.time.Duration;
import java.time.Instant;
import java.util.List;

record TrailRecord(
        String id,
        String userId,
        String title,
        String source,
        List<String> memoryIds,
        Instant startedAt,
        Instant finishedAt,
        String sourceWallId) {
    long elapsedSeconds() {
        return Math.max(0, Duration.between(startedAt, finishedAt).toSeconds());
    }
}
