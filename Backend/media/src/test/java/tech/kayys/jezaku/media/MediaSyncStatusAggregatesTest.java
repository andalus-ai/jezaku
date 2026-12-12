package tech.kayys.jezaku.media;

import org.junit.jupiter.api.Test;
import tech.kayys.jezaku.media.MediaDtos.MediaMemorySnapshotSyncActiveDispatch;
import tech.kayys.jezaku.media.MediaDtos.MediaMemorySnapshotSyncActiveRun;
import tech.kayys.jezaku.media.MediaDtos.MediaMemorySnapshotSyncAttention;
import tech.kayys.jezaku.media.MediaDtos.MediaMemorySnapshotSyncDispatchHistorySummary;
import tech.kayys.jezaku.media.MediaDtos.MediaMemorySnapshotSyncFailureSummary;
import tech.kayys.jezaku.media.MediaDtos.MediaMemorySnapshotSyncRunHint;
import tech.kayys.jezaku.media.MediaDtos.MediaMemorySnapshotSyncRunHistorySummary;
import tech.kayys.jezaku.media.MediaDtos.MediaMemorySnapshotSyncStatusResponse;
import tech.kayys.jezaku.media.MediaDtos.MediaMemorySnapshotSyncStatusesHeadline;
import tech.kayys.jezaku.media.MediaDtos.MediaMemorySnapshotSyncStatusesSummary;

import java.time.Instant;
import java.util.ArrayList;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertSame;
import static org.junit.jupiter.api.Assertions.assertTrue;

class MediaSyncStatusAggregatesTest {
    private static final Instant NOW = Instant.parse("2026-12-11T09:00:00Z");

    @Test
    void statusesSortByAttentionThenLagThenPendingThenConsumerId() {
        MediaMemorySnapshotSyncStatusResponse critical = status("z", "failed", 1, 0, 0, 5, false, false);
        MediaMemorySnapshotSyncStatusResponse bigLag = status("b", "pending", 3, 10, 2, 9, false, false);
        MediaMemorySnapshotSyncStatusResponse smallLag = status("a", "pending", 3, 4, 7, 9, false, false);
        MediaMemorySnapshotSyncStatusResponse morePending = status("c", "pending", 3, 4, 8, 9, false, false);
        MediaMemorySnapshotSyncStatusResponse tieA = status("m", "pending", 3, 4, 7, 9, false, false);
        MediaMemorySnapshotSyncStatusResponse tieB = status("n", "pending", 3, 4, 7, 9, false, false);

        List<MediaMemorySnapshotSyncStatusResponse> sorted = new ArrayList<>(
                List.of(tieB, smallLag, critical, morePending, bigLag, tieA));
        sorted.sort(MediaSyncStatusAggregates::compareSyncStatusPriority);

        assertEquals(
                List.of("z", "b", "c", "a", "m", "n"),
                sorted.stream().map(MediaMemorySnapshotSyncStatusResponse::consumerId).toList());
    }

    @Test
    void noRecommendedRunWhileRunningOrWhenNothingShouldRun() {
        MediaMemorySnapshotSyncRunHint hint = hint("a", true);
        assertNull(MediaSyncStatusAggregates.recommendedStatusRun(
                statusWith("a", activeRun(true, false), failure(false, false, false), hint)));
        assertNull(MediaSyncStatusAggregates.recommendedStatusRun(
                statusWith("a", activeRun(false, false), failure(false, false, false), hint("a", false))));
    }

    @Test
    void healthyStatusRecommendsItsOwnNextRun() {
        MediaMemorySnapshotSyncRunHint hint = hint("a", true);
        assertSame(hint, MediaSyncStatusAggregates.recommendedStatusRun(
                statusWith("a", activeRun(false, false), failure(false, false, false), hint)));
    }

    @Test
    void failedStatusRecommendsRetryOnlyWhenReady() {
        MediaMemorySnapshotSyncRunHint hint = hint("a", true);
        assertNull(MediaSyncStatusAggregates.recommendedStatusRun(
                statusWith("a", activeRun(false, false), failure(true, false, false), hint)));

        MediaMemorySnapshotSyncRunHint retry = MediaSyncStatusAggregates.recommendedStatusRun(
                statusWith("a", activeRun(false, false), failure(true, true, false), hint));
        assertTrue(retry.shouldRun());
        assertTrue(retry.retryable());
        assertEquals("POST", retry.method());
        assertEquals("/media/events/memory-snapshots/retry", retry.path());
        assertEquals("a", retry.consumerId());
        assertEquals(hint.limit(), retry.limit());
    }

    @Test
    void firstStatusWithARecommendationWins() {
        MediaMemorySnapshotSyncStatusResponse blocked =
                statusWith("a", activeRun(true, false), failure(false, false, false), hint("a", true));
        MediaMemorySnapshotSyncStatusResponse runnable =
                statusWith("b", activeRun(false, false), failure(false, false, false), hint("b", true));

        assertEquals("b", MediaSyncStatusAggregates.recommendedStatusRun(List.of(blocked, runnable)).consumerId());
        assertNull(MediaSyncStatusAggregates.recommendedStatusRun(List.of(blocked)));
        assertNull(MediaSyncStatusAggregates.recommendedStatusRun(List.of()));
    }

    @Test
    void summaryCountsStatesRunsAndTotals() {
        MediaMemorySnapshotSyncStatusResponse healthy =
                statusWith("a", "healthy", 0, 0, 0, activeRun(false, false), failure(false, false, false), hint("a", false));
        MediaMemorySnapshotSyncStatusResponse pending =
                statusWith("b", "pending", 4, 6, 2, activeRun(true, true), failure(false, false, false), hint("b", true));
        MediaMemorySnapshotSyncStatusResponse failed =
                statusWith("c", "failed", 10, 3, 1, activeRun(false, false), failure(true, true, true), hint("c", true));

        MediaMemorySnapshotSyncStatusesSummary summary =
                MediaSyncStatusAggregates.syncStatusesSummary(List.of(healthy, pending, failed));

        assertEquals(1, summary.healthyCount());
        assertEquals(1, summary.pendingCount());
        assertEquals(1, summary.failedCount());
        assertEquals(1, summary.activeRunCount());
        assertEquals(1, summary.overdueRunCount());
        assertEquals(1, summary.retryReadyCount());
        assertEquals(1, summary.escalationRecommendedCount());
        assertEquals(9, summary.totalPendingEventCount());
        assertEquals(3, summary.totalPendingSnapshotCount());
        assertEquals(14L, summary.totalSequenceLag());
    }

    @Test
    void emptySummaryIsAllZero() {
        MediaMemorySnapshotSyncStatusesSummary summary = MediaSyncStatusAggregates.syncStatusesSummary(List.of());
        assertEquals(0, summary.healthyCount() + summary.pendingCount() + summary.failedCount());
        assertEquals(0L, summary.totalSequenceLag());
    }

    @Test
    void opsHealthFollowsTheMostSevereSignal() {
        assertEquals("critical", health("critical", false, null, null));
        assertEquals("waiting", health("work", true, null, null));
        assertEquals("waiting", health("waiting", false, null, null));
        assertEquals("warning", health("warning", false, null, null));
        assertEquals("warning", health(null, false, null, dispatchSummary("failed", "ok")));
        assertEquals("slow", health(null, false, runSummary("slow"), null));
        assertEquals("slow", health(null, false, null, dispatchSummary("completed", "slow")));
        assertEquals("work", health("work", false, null, null));
        assertEquals("healthy", health(null, false, runSummary("ok"), dispatchSummary("completed", "ok")));
        assertEquals("healthy", health("none", false, null, null));
    }

    @Test
    void criticalBeatsAnActiveDispatchButActiveDispatchBeatsWarning() {
        assertEquals("critical", health("critical", true, null, null));
        assertEquals("waiting", health("warning", true, null, null));
    }

    @Test
    void opsRecommendedActionWaitsForAnActiveDispatch() {
        MediaMemorySnapshotSyncStatusesHeadline headline =
                new MediaMemorySnapshotSyncStatusesHeadline("a", 1, "work", "pending_sync", "run_sync");
        assertEquals("wait", MediaSyncStatusAggregates.syncOpsRecommendedAction(headline, activeDispatch(true)));
        assertEquals("run_sync", MediaSyncStatusAggregates.syncOpsRecommendedAction(headline, activeDispatch(false)));
        assertEquals("run_sync", MediaSyncStatusAggregates.syncOpsRecommendedAction(headline, null));
        assertEquals("none", MediaSyncStatusAggregates.syncOpsRecommendedAction(null, null));
    }

    private static String health(
            String headlineLevel,
            boolean dispatchActive,
            MediaMemorySnapshotSyncRunHistorySummary run,
            MediaMemorySnapshotSyncDispatchHistorySummary dispatch) {
        MediaMemorySnapshotSyncStatusesHeadline headline = headlineLevel == null
                ? null
                : new MediaMemorySnapshotSyncStatusesHeadline("a", 1, headlineLevel, "reason", "none");
        return MediaSyncStatusAggregates.syncOpsHealth(headline, activeDispatch(dispatchActive), run, dispatch);
    }

    private static MediaMemorySnapshotSyncActiveDispatch activeDispatch(boolean inProgress) {
        return new MediaMemorySnapshotSyncActiveDispatch(
                inProgress, inProgress ? "d1" : null, NOW, 1L, 3, inProgress ? "running" : "idle", "none");
    }

    private static MediaMemorySnapshotSyncRunHistorySummary runSummary(String performanceHealth) {
        return new MediaMemorySnapshotSyncRunHistorySummary(
                0, 0, 0, 0, 0, 0, 0, null, null, null, null, null, 0L, null, null, 0L, 0, false, false,
                performanceHealth);
    }

    private static MediaMemorySnapshotSyncDispatchHistorySummary dispatchSummary(
            String latestOutcome, String performanceHealth) {
        return new MediaMemorySnapshotSyncDispatchHistorySummary(
                0, 0, 0, 0, 0, 0, 0, null, latestOutcome, null, null, null, 0L, null, null, 0L, 0, false, false,
                performanceHealth);
    }

    private static MediaMemorySnapshotSyncRunHint hint(String consumerId, boolean shouldRun) {
        return new MediaMemorySnapshotSyncRunHint(shouldRun, false, "POST", "/run", consumerId, 5L, 25);
    }

    private static MediaMemorySnapshotSyncActiveRun activeRun(boolean inProgress, boolean overdue) {
        return new MediaMemorySnapshotSyncActiveRun(
                inProgress, inProgress ? "r1" : null, NOW, null, 5, overdue, "idle", "none");
    }

    private static MediaMemorySnapshotSyncFailureSummary failure(
            boolean hasFailure, boolean retryReady, boolean escalation) {
        return new MediaMemorySnapshotSyncFailureSummary(
                hasFailure, hasFailure ? 1 : 0, "none", 0, null, retryReady, escalation, null, null, null);
    }

    private static MediaMemorySnapshotSyncStatusResponse status(
            String consumerId,
            String syncState,
            int priority,
            long lag,
            int pendingSnapshots,
            int pendingEvents,
            boolean inProgress,
            boolean overdue) {
        return build(consumerId, syncState, priority, lag, pendingEvents, pendingSnapshots,
                activeRun(inProgress, overdue), failure(false, false, false), hint(consumerId, true));
    }

    private static MediaMemorySnapshotSyncStatusResponse statusWith(
            String consumerId,
            MediaMemorySnapshotSyncActiveRun activeRun,
            MediaMemorySnapshotSyncFailureSummary failure,
            MediaMemorySnapshotSyncRunHint nextRun) {
        return build(consumerId, "pending", 3, 1, 1, 1, activeRun, failure, nextRun);
    }

    private static MediaMemorySnapshotSyncStatusResponse statusWith(
            String consumerId,
            String syncState,
            long lag,
            int pendingEvents,
            int pendingSnapshots,
            MediaMemorySnapshotSyncActiveRun activeRun,
            MediaMemorySnapshotSyncFailureSummary failure,
            MediaMemorySnapshotSyncRunHint nextRun) {
        return build(consumerId, syncState, 3, lag, pendingEvents, pendingSnapshots, activeRun, failure, nextRun);
    }

    private static MediaMemorySnapshotSyncStatusResponse build(
            String consumerId,
            String syncState,
            int priority,
            long lag,
            int pendingEvents,
            int pendingSnapshots,
            MediaMemorySnapshotSyncActiveRun activeRun,
            MediaMemorySnapshotSyncFailureSummary failure,
            MediaMemorySnapshotSyncRunHint nextRun) {
        return new MediaMemorySnapshotSyncStatusResponse(
                consumerId,
                0L,
                lag,
                lag,
                pendingEvents,
                pendingSnapshots,
                pendingSnapshots > 0,
                syncState,
                "none",
                "reason",
                new MediaMemorySnapshotSyncAttention(priority, "work", "reason", "none"),
                nextRun,
                activeRun,
                failure,
                null,
                NOW);
    }
}
