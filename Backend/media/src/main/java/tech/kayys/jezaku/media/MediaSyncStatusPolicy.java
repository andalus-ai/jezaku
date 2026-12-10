package tech.kayys.jezaku.media;

import tech.kayys.jezaku.media.MediaDtos.MediaMemorySnapshotSyncActiveRun;
import tech.kayys.jezaku.media.MediaDtos.MediaMemorySnapshotSyncAttention;
import tech.kayys.jezaku.media.MediaDtos.MediaMemorySnapshotSyncFailureSummary;
import tech.kayys.jezaku.media.MediaDtos.MediaMemorySnapshotSyncRunHistoryEntry;
import tech.kayys.jezaku.media.MediaDtos.MediaMemorySnapshotSyncStatusResponse;
import tech.kayys.jezaku.media.MediaDtos.MediaMemorySnapshotSyncStatusesHeadline;

import java.time.Duration;
import java.time.Instant;
import java.util.List;

/**
 * Pure decision rules for memory-snapshot sync status: sync state, attention
 * priority, failure/retry escalation, and performance health. Stateless so it
 * can be unit-tested without Quarkus; {@link MediaService} supplies the data.
 */
final class MediaSyncStatusPolicy {
    private static final int SYNC_FAILURE_ESCALATION_COUNT = 3;
    private static final int SYNC_FAILURE_FIRST_RETRY_DELAY_SECONDS = 30;
    private static final int SYNC_FAILURE_SECOND_RETRY_DELAY_SECONDS = 60;
    private static final int SYNC_FAILURE_ESCALATED_RETRY_DELAY_SECONDS = 300;
    static final String SYNC_OUTCOME_FAILED = "failed";
    static final String SYNC_STATE_FAILED = "failed";
    static final String SYNC_STATE_HEALTHY = "healthy";
    static final String SYNC_STATE_PENDING = "pending";
    private static final String SYNC_ACTION_INSPECT_LAST_RUN = "inspect_last_run";
    static final String SYNC_ACTION_NONE = "none";
    private static final String SYNC_ACTION_RETRY = "retry_sync";
    private static final String SYNC_ACTION_RUN = "run_sync";
    static final String ACTIVE_RUN_ACTION_INSPECT_MEMORY = "inspect_memory_service";
    static final String ACTIVE_RUN_ACTION_WAIT = "wait";
    private static final String PERFORMANCE_HEALTH_IDLE = "idle";
    private static final String PERFORMANCE_HEALTH_OK = "ok";
    static final String PERFORMANCE_HEALTH_SLOW = "slow";
    static final String ATTENTION_LEVEL_CRITICAL = "critical";
    private static final String ATTENTION_LEVEL_NONE = "none";
    static final String ATTENTION_LEVEL_WAITING = "waiting";
    static final String ATTENTION_LEVEL_WARNING = "warning";
    static final String ATTENTION_LEVEL_WORK = "work";
    private static final String ATTENTION_REASON_CAUGHT_UP = "caught_up";
    private static final String ATTENTION_REASON_ESCALATED_FAILURES = "escalated_failures";
    private static final String ATTENTION_REASON_LAST_SYNC_FAILED = "last_sync_failed";
    private static final String ATTENTION_REASON_PENDING_SYNC = "pending_sync";
    private static final String ATTENTION_REASON_RETRY_READY = "retry_ready";
    private static final String ATTENTION_REASON_SYNC_IN_PROGRESS = "sync_in_progress";
    private static final String ATTENTION_REASON_SYNC_OVERDUE = "sync_overdue";
    static final String DISPATCH_STOPPED_RUN_FAILED = "run_failed";
    static final String DISPATCH_HISTORY_OUTCOME_COMPLETED = "completed";
    static final String DISPATCH_HISTORY_OUTCOME_FAILED = "failed";
    static final String DISPATCH_HISTORY_OUTCOME_SKIPPED = "skipped";

    private MediaSyncStatusPolicy() {
    }

    static String syncState(long sequenceLag, MediaMemorySnapshotSyncRunHistoryEntry lastRun) {
        if (sequenceLag > 0
                && lastRun != null
                && SYNC_OUTCOME_FAILED.equals(lastRun.outcome())) {
            return SYNC_STATE_FAILED;
        }
        if (sequenceLag > 0) {
            return SYNC_STATE_PENDING;
        }
        return SYNC_STATE_HEALTHY;
    }

    static String recommendedSyncAction(String syncState) {
        if (SYNC_STATE_FAILED.equals(syncState)) {
            return SYNC_ACTION_INSPECT_LAST_RUN;
        }
        if (SYNC_STATE_PENDING.equals(syncState)) {
            return SYNC_ACTION_RUN;
        }
        return SYNC_ACTION_NONE;
    }

    static String syncStatusReason(String syncState, int pendingSnapshotCount) {
        if (SYNC_STATE_FAILED.equals(syncState)) {
            return "last sync run failed while pending snapshots remain";
        }
        if (SYNC_STATE_PENDING.equals(syncState) && pendingSnapshotCount > 0) {
            return "memory snapshots are waiting for sync";
        }
        if (SYNC_STATE_PENDING.equals(syncState)) {
            return "lifecycle events are waiting for checkpoint advancement";
        }
        return "memory snapshot sync is caught up";
    }

    static MediaMemorySnapshotSyncAttention syncAttention(
            String syncState,
            String recommendedAction,
            MediaMemorySnapshotSyncActiveRun activeRun,
            MediaMemorySnapshotSyncFailureSummary failure) {
        if (SYNC_STATE_FAILED.equals(syncState)) {
            return new MediaMemorySnapshotSyncAttention(
                    0,
                    ATTENTION_LEVEL_CRITICAL,
                    ATTENTION_REASON_LAST_SYNC_FAILED,
                    SYNC_ACTION_INSPECT_LAST_RUN);
        }
        if (activeRun.overdue()) {
            return new MediaMemorySnapshotSyncAttention(
                    1,
                    ATTENTION_LEVEL_CRITICAL,
                    ATTENTION_REASON_SYNC_OVERDUE,
                    ACTIVE_RUN_ACTION_INSPECT_MEMORY);
        }
        if (failure.escalationRecommended()) {
            return new MediaMemorySnapshotSyncAttention(
                    2,
                    ATTENTION_LEVEL_CRITICAL,
                    ATTENTION_REASON_ESCALATED_FAILURES,
                    SYNC_ACTION_INSPECT_LAST_RUN);
        }
        if (activeRun.inProgress()) {
            return new MediaMemorySnapshotSyncAttention(
                    3,
                    ATTENTION_LEVEL_WAITING,
                    ATTENTION_REASON_SYNC_IN_PROGRESS,
                    ACTIVE_RUN_ACTION_WAIT);
        }
        if (failure.retryReady()) {
            return new MediaMemorySnapshotSyncAttention(
                    4,
                    ATTENTION_LEVEL_WARNING,
                    ATTENTION_REASON_RETRY_READY,
                    SYNC_ACTION_RETRY);
        }
        if (SYNC_STATE_PENDING.equals(syncState)) {
            return new MediaMemorySnapshotSyncAttention(
                    5,
                    ATTENTION_LEVEL_WORK,
                    ATTENTION_REASON_PENDING_SYNC,
                    SYNC_ACTION_RUN);
        }
        return new MediaMemorySnapshotSyncAttention(
                6,
                ATTENTION_LEVEL_NONE,
                ATTENTION_REASON_CAUGHT_UP,
                recommendedAction);
    }

    static MediaMemorySnapshotSyncStatusesHeadline syncStatusesHeadline(
            List<MediaMemorySnapshotSyncStatusResponse> statuses) {
        if (statuses.isEmpty()) {
            return new MediaMemorySnapshotSyncStatusesHeadline(
                    null,
                    6,
                    ATTENTION_LEVEL_NONE,
                    ATTENTION_REASON_CAUGHT_UP,
                    SYNC_ACTION_NONE);
        }
        MediaMemorySnapshotSyncStatusResponse status = statuses.getFirst();
        MediaMemorySnapshotSyncAttention attention = status.attention();
        return new MediaMemorySnapshotSyncStatusesHeadline(
                status.consumerId(),
                attention.priority(),
                attention.level(),
                attention.reason(),
                attention.recommendedAction());
    }

    static long durationMillis(Instant startedAt, Instant completedAt) {
        if (startedAt == null || completedAt == null) {
            return 0L;
        }
        return Math.max(0L, Duration.between(startedAt, completedAt).toMillis());
    }

    static String performanceHealth(boolean hasHistory, int slowCount) {
        if (!hasHistory) {
            return PERFORMANCE_HEALTH_IDLE;
        }
        return slowCount > 0 ? PERFORMANCE_HEALTH_SLOW : PERFORMANCE_HEALTH_OK;
    }

    static MediaMemorySnapshotSyncFailureSummary syncFailureSummary(
            List<MediaMemorySnapshotSyncRunHistoryEntry> recentRuns,
            Instant checkedAt) {
        int consecutiveFailureCount = 0;
        boolean countingConsecutiveFailures = true;
        MediaMemorySnapshotSyncRunHistoryEntry lastFailedRun = null;
        for (MediaMemorySnapshotSyncRunHistoryEntry run : recentRuns) {
            boolean failed = SYNC_OUTCOME_FAILED.equals(run.outcome());
            if (failed && lastFailedRun == null) {
                lastFailedRun = run;
            }
            if (countingConsecutiveFailures && failed) {
                consecutiveFailureCount++;
                continue;
            }
            countingConsecutiveFailures = false;
        }
        int nextRetryDelaySeconds = syncFailureRetryDelaySeconds(consecutiveFailureCount);
        Instant nextRetryAt = nextRetryAt(lastFailedRun, consecutiveFailureCount, nextRetryDelaySeconds);
        return new MediaMemorySnapshotSyncFailureSummary(
                lastFailedRun != null,
                consecutiveFailureCount,
                syncFailureSeverity(lastFailedRun != null, consecutiveFailureCount),
                nextRetryDelaySeconds,
                nextRetryAt,
                nextRetryAt != null && !checkedAt.isBefore(nextRetryAt),
                consecutiveFailureCount >= SYNC_FAILURE_ESCALATION_COUNT,
                lastFailedRun == null ? null : lastFailedRun.runId(),
                lastFailedRun == null ? null : lastFailedRun.errorMessage(),
                lastFailedRun == null ? null : lastFailedRun.completedAt());
    }

    static Instant nextRetryAt(
            MediaMemorySnapshotSyncRunHistoryEntry lastFailedRun,
            int consecutiveFailureCount,
            int retryDelaySeconds) {
        if (lastFailedRun == null || consecutiveFailureCount <= 0 || retryDelaySeconds <= 0) {
            return null;
        }
        return lastFailedRun.completedAt().plusSeconds(retryDelaySeconds);
    }

    static String syncFailureSeverity(boolean hasFailure, int consecutiveFailureCount) {
        if (!hasFailure) {
            return "none";
        }
        if (consecutiveFailureCount <= 0) {
            return "resolved";
        }
        if (consecutiveFailureCount >= SYNC_FAILURE_ESCALATION_COUNT) {
            return "critical";
        }
        return "warning";
    }

    static int syncFailureRetryDelaySeconds(int consecutiveFailureCount) {
        if (consecutiveFailureCount <= 0) {
            return 0;
        }
        if (consecutiveFailureCount == 1) {
            return SYNC_FAILURE_FIRST_RETRY_DELAY_SECONDS;
        }
        if (consecutiveFailureCount == 2) {
            return SYNC_FAILURE_SECOND_RETRY_DELAY_SECONDS;
        }
        return SYNC_FAILURE_ESCALATED_RETRY_DELAY_SECONDS;
    }

    static int suggestedSyncLimit(int pendingEventCount, int defaultLimit, int maxLimit) {
        if (pendingEventCount <= 0) {
            return defaultLimit;
        }
        return Math.min(pendingEventCount, maxLimit);
    }

    static String syncDispatchOutcome(MediaMemorySnapshotSyncDispatchRecord dispatch) {
        if (!dispatch.dispatched()) {
            return DISPATCH_HISTORY_OUTCOME_SKIPPED;
        }
        if (DISPATCH_STOPPED_RUN_FAILED.equals(dispatch.stoppedReason())
                || SYNC_OUTCOME_FAILED.equals(dispatch.latestOutcome())) {
            return DISPATCH_HISTORY_OUTCOME_FAILED;
        }
        return DISPATCH_HISTORY_OUTCOME_COMPLETED;
    }
}
