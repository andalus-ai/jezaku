package tech.kayys.jezaku.spatial;

import java.util.Map;

/** Totals over all of one user's completed trails. */
record TrailStats(
        int completedTrailCount,
        int reachedStopCount,
        long totalElapsedSeconds,
        String fastestTrailId,
        String latestTrailId,
        Map<String, Integer> sourceCounts) {
}
