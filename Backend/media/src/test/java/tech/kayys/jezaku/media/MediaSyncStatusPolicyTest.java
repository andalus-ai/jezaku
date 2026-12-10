package tech.kayys.jezaku.media;

import org.junit.jupiter.api.Test;
import tech.kayys.jezaku.media.MediaDtos.MediaMemorySnapshotSyncActiveRun;
import tech.kayys.jezaku.media.MediaDtos.MediaMemorySnapshotSyncAttention;
import tech.kayys.jezaku.media.MediaDtos.MediaMemorySnapshotSyncFailureSummary;
import tech.kayys.jezaku.media.MediaDtos.MediaMemorySnapshotSyncRunHistoryEntry;

import java.time.Instant;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

class MediaSyncStatusPolicyTest {
    private static final Instant NOW = Instant.parse("2026-12-10T09:00:00Z");

    @Test
    void syncStateReflectsLagAndLastRunOutcome() {
        assertEquals("healthy", MediaSyncStatusPolicy.syncState(0, run("succeeded", NOW)));
        assertEquals("healthy", MediaSyncStatusPolicy.syncState(0, run("failed", NOW)));
        assertEquals("pending", MediaSyncStatusPolicy.syncState(3, null));
        assertEquals("pending", MediaSyncStatusPolicy.syncState(3, run("succeeded", NOW)));
        assertEquals("failed", MediaSyncStatusPolicy.syncState(3, run("failed", NOW)));
    }

    @Test
    void recommendedActionAndReasonFollowSyncState() {
        assertEquals("inspect_last_run", MediaSyncStatusPolicy.recommendedSyncAction("failed"));
        assertEquals("run_sync", MediaSyncStatusPolicy.recommendedSyncAction("pending"));
        assertEquals("none", MediaSyncStatusPolicy.recommendedSyncAction("healthy"));

        assertEquals(
                "last sync run failed while pending snapshots remain",
                MediaSyncStatusPolicy.syncStatusReason("failed", 0));
        assertEquals(
                "memory snapshots are waiting for sync",
                MediaSyncStatusPolicy.syncStatusReason("pending", 2));
        assertEquals(
                "lifecycle events are waiting for checkpoint advancement",
                MediaSyncStatusPolicy.syncStatusReason("pending", 0));
        assertEquals(
                "memory snapshot sync is caught up",
                MediaSyncStatusPolicy.syncStatusReason("healthy", 0));
    }

    @Test
    void failureSeverityAndRetryDelayEscalate() {
        assertEquals("none", MediaSyncStatusPolicy.syncFailureSeverity(false, 5));
        assertEquals("resolved", MediaSyncStatusPolicy.syncFailureSeverity(true, 0));
        assertEquals("warning", MediaSyncStatusPolicy.syncFailureSeverity(true, 1));
        assertEquals("warning", MediaSyncStatusPolicy.syncFailureSeverity(true, 2));
        assertEquals("critical", MediaSyncStatusPolicy.syncFailureSeverity(true, 3));

        assertEquals(0, MediaSyncStatusPolicy.syncFailureRetryDelaySeconds(0));
        assertEquals(30, MediaSyncStatusPolicy.syncFailureRetryDelaySeconds(1));
        assertEquals(60, MediaSyncStatusPolicy.syncFailureRetryDelaySeconds(2));
        assertEquals(300, MediaSyncStatusPolicy.syncFailureRetryDelaySeconds(3));
        assertEquals(300, MediaSyncStatusPolicy.syncFailureRetryDelaySeconds(10));
    }

    @Test
    void failureSummaryCountsOnlyTheLatestConsecutiveFailures() {
        Instant failedAt = NOW.minusSeconds(20);
        List<MediaMemorySnapshotSyncRunHistoryEntry> runs = List.of(
                run("failed", failedAt, "run-3", "boom"),
                run("failed", failedAt.minusSeconds(60), "run-2", "older"),
                run("succeeded", failedAt.minusSeconds(120), "run-1", null),
                run("failed", failedAt.minusSeconds(180), "run-0", "ancient"));

        MediaMemorySnapshotSyncFailureSummary summary = MediaSyncStatusPolicy.syncFailureSummary(runs, NOW);

        assertTrue(summary.hasFailure());
        assertEquals(2, summary.consecutiveFailureCount());
        assertEquals("warning", summary.severity());
        assertEquals(60, summary.nextRetryDelaySeconds());
        assertEquals(failedAt.plusSeconds(60), summary.nextRetryAt());
        assertFalse(summary.retryReady());
        assertFalse(summary.escalationRecommended());
        assertEquals("run-3", summary.lastFailedRunId());
        assertEquals("boom", summary.lastErrorMessage());
        assertEquals(failedAt, summary.lastFailedAt());
    }

    @Test
    void failureSummaryBecomesRetryReadyAndEscalatesAfterThreeFailures() {
        Instant failedAt = NOW.minusSeconds(400);
        List<MediaMemorySnapshotSyncRunHistoryEntry> runs = List.of(
                run("failed", failedAt, "run-3", "a"),
                run("failed", failedAt.minusSeconds(60), "run-2", "b"),
                run("failed", failedAt.minusSeconds(120), "run-1", "c"));

        MediaMemorySnapshotSyncFailureSummary summary = MediaSyncStatusPolicy.syncFailureSummary(runs, NOW);

        assertEquals(3, summary.consecutiveFailureCount());
        assertEquals("critical", summary.severity());
        assertEquals(300, summary.nextRetryDelaySeconds());
        assertTrue(summary.retryReady());
        assertTrue(summary.escalationRecommended());
    }

    @Test
    void failureSummaryWithoutFailuresHasNoRetry() {
        MediaMemorySnapshotSyncFailureSummary summary = MediaSyncStatusPolicy.syncFailureSummary(
                List.of(run("succeeded", NOW, "run-1", null)), NOW);

        assertFalse(summary.hasFailure());
        assertEquals(0, summary.consecutiveFailureCount());
        assertEquals("none", summary.severity());
        assertNull(summary.nextRetryAt());
        assertFalse(summary.retryReady());
        assertNull(summary.lastFailedRunId());
    }

    @Test
    void attentionPicksTheMostUrgentCondition() {
        MediaMemorySnapshotSyncActiveRun idle = activeRun(false, false);
        MediaMemorySnapshotSyncFailureSummary quiet = failure(false, false);

        assertAttention(0, "critical", "last_sync_failed", "inspect_last_run",
                MediaSyncStatusPolicy.syncAttention("failed", "inspect_last_run", activeRun(true, true), failure(true, true)));
        assertAttention(1, "critical", "sync_overdue", "inspect_memory_service",
                MediaSyncStatusPolicy.syncAttention("pending", "run_sync", activeRun(true, true), failure(true, true)));
        assertAttention(2, "critical", "escalated_failures", "inspect_last_run",
                MediaSyncStatusPolicy.syncAttention("pending", "run_sync", activeRun(true, false), failure(false, true)));
        assertAttention(3, "waiting", "sync_in_progress", "wait",
                MediaSyncStatusPolicy.syncAttention("pending", "run_sync", activeRun(true, false), failure(true, false)));
        assertAttention(4, "warning", "retry_ready", "retry_sync",
                MediaSyncStatusPolicy.syncAttention("pending", "run_sync", idle, failure(true, false)));
        assertAttention(5, "work", "pending_sync", "run_sync",
                MediaSyncStatusPolicy.syncAttention("pending", "run_sync", idle, quiet));
        assertAttention(6, "none", "caught_up", "none",
                MediaSyncStatusPolicy.syncAttention("healthy", "none", idle, quiet));
    }

    @Test
    void headlineOfNoStatusesIsCaughtUp() {
        var headline = MediaSyncStatusPolicy.syncStatusesHeadline(List.of());

        assertNull(headline.consumerId());
        assertEquals(6, headline.priority());
        assertEquals("none", headline.level());
        assertEquals("caught_up", headline.reason());
        assertEquals("none", headline.recommendedAction());
    }

    @Test
    void suggestedLimitIsClampedToTheEventLimits() {
        assertEquals(50, MediaSyncStatusPolicy.suggestedSyncLimit(0, 50, 100));
        assertEquals(50, MediaSyncStatusPolicy.suggestedSyncLimit(-4, 50, 100));
        assertEquals(7, MediaSyncStatusPolicy.suggestedSyncLimit(7, 50, 100));
        assertEquals(100, MediaSyncStatusPolicy.suggestedSyncLimit(250, 50, 100));
    }

    @Test
    void performanceHealthAndDurations() {
        assertEquals("idle", MediaSyncStatusPolicy.performanceHealth(false, 3));
        assertEquals("ok", MediaSyncStatusPolicy.performanceHealth(true, 0));
        assertEquals("slow", MediaSyncStatusPolicy.performanceHealth(true, 1));

        assertEquals(0L, MediaSyncStatusPolicy.durationMillis(null, NOW));
        assertEquals(0L, MediaSyncStatusPolicy.durationMillis(NOW, null));
        assertEquals(0L, MediaSyncStatusPolicy.durationMillis(NOW, NOW.minusSeconds(5)));
        assertEquals(2_500L, MediaSyncStatusPolicy.durationMillis(NOW, NOW.plusMillis(2_500)));
    }

    @Test
    void dispatchOutcomeIsSkippedFailedOrCompleted() {
        assertEquals("skipped", MediaSyncStatusPolicy.syncDispatchOutcome(dispatch(false, null, null)));
        assertEquals("failed", MediaSyncStatusPolicy.syncDispatchOutcome(dispatch(true, "run_failed", "succeeded")));
        assertEquals("failed", MediaSyncStatusPolicy.syncDispatchOutcome(dispatch(true, null, "failed")));
        assertEquals("completed", MediaSyncStatusPolicy.syncDispatchOutcome(dispatch(true, "max_runs_reached", "succeeded")));
    }

    private static void assertAttention(
            int priority,
            String level,
            String reason,
            String action,
            MediaMemorySnapshotSyncAttention attention) {
        assertEquals(priority, attention.priority());
        assertEquals(level, attention.level());
        assertEquals(reason, attention.reason());
        assertEquals(action, attention.recommendedAction());
    }

    private static MediaMemorySnapshotSyncActiveRun activeRun(boolean inProgress, boolean overdue) {
        return new MediaMemorySnapshotSyncActiveRun(
                inProgress, inProgress ? "run-x" : null, null, null, 5, overdue, "idle", "none");
    }

    private static MediaMemorySnapshotSyncFailureSummary failure(boolean retryReady, boolean escalation) {
        return new MediaMemorySnapshotSyncFailureSummary(
                retryReady || escalation, 1, "warning", 30, null, retryReady, escalation, null, null, null);
    }

    private static MediaMemorySnapshotSyncRunHistoryEntry run(String outcome, Instant completedAt) {
        return run(outcome, completedAt, "run-1", null);
    }

    private static MediaMemorySnapshotSyncRunHistoryEntry run(
            String outcome,
            Instant completedAt,
            String runId,
            String error) {
        return new MediaMemorySnapshotSyncRunHistoryEntry(
                runId, "memory-snapshots", 0L, 0L, false, 0, 0, false,
                outcome, error, completedAt.minusSeconds(1), completedAt, 1_000L);
    }

    private static MediaMemorySnapshotSyncDispatchRecord dispatch(
            boolean dispatched,
            String stoppedReason,
            String latestOutcome) {
        return new MediaMemorySnapshotSyncDispatchRecord(
                "dispatch-1", dispatched, null, stoppedReason, null, null, null, null,
                null, null, latestOutcome, null, 1, 1, NOW, NOW);
    }
}
