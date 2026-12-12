package tech.kayys.jezaku.media;

import tech.kayys.jezaku.media.MediaDtos.MediaMemorySnapshotSyncActiveDispatch;
import tech.kayys.jezaku.media.MediaDtos.MediaMemorySnapshotSyncDispatchHistorySummary;
import tech.kayys.jezaku.media.MediaDtos.MediaMemorySnapshotSyncRunHint;
import tech.kayys.jezaku.media.MediaDtos.MediaMemorySnapshotSyncRunHistorySummary;
import tech.kayys.jezaku.media.MediaDtos.MediaMemorySnapshotSyncStatusResponse;
import tech.kayys.jezaku.media.MediaDtos.MediaMemorySnapshotSyncStatusesHeadline;
import tech.kayys.jezaku.media.MediaDtos.MediaMemorySnapshotSyncStatusesSummary;

import java.util.List;

import static tech.kayys.jezaku.media.MediaSyncStatusPolicy.ATTENTION_LEVEL_CRITICAL;
import static tech.kayys.jezaku.media.MediaSyncStatusPolicy.ATTENTION_LEVEL_WAITING;
import static tech.kayys.jezaku.media.MediaSyncStatusPolicy.ATTENTION_LEVEL_WARNING;
import static tech.kayys.jezaku.media.MediaSyncStatusPolicy.ATTENTION_LEVEL_WORK;
import static tech.kayys.jezaku.media.MediaSyncStatusPolicy.DISPATCH_HISTORY_OUTCOME_FAILED;
import static tech.kayys.jezaku.media.MediaSyncStatusPolicy.PERFORMANCE_HEALTH_SLOW;
import static tech.kayys.jezaku.media.MediaSyncStatusPolicy.SYNC_ACTION_NONE;
import static tech.kayys.jezaku.media.MediaSyncStatusPolicy.SYNC_STATE_FAILED;
import static tech.kayys.jezaku.media.MediaSyncStatusPolicy.SYNC_STATE_HEALTHY;
import static tech.kayys.jezaku.media.MediaSyncStatusPolicy.SYNC_STATE_PENDING;

/**
 * Rules that combine several consumers' sync statuses into one answer: which
 * to show first, which run to recommend, the counts for the summary, and the
 * overall ops health. Stateless so it can be unit-tested without Quarkus;
 * {@link MediaService} supplies the statuses.
 */
final class MediaSyncStatusAggregates {
    static final String ACTIVE_DISPATCH_ACTION_WAIT = "wait";
    static final String MEMORY_SYNC_RETRY_PATH = "/media/events/memory-snapshots/retry";

    private MediaSyncStatusAggregates() {
    }

    static int compareSyncStatusPriority(
            MediaMemorySnapshotSyncStatusResponse left,
            MediaMemorySnapshotSyncStatusResponse right) {
        int priority = Integer.compare(syncStatusPriority(left), syncStatusPriority(right));
        if (priority != 0) {
            return priority;
        }
        int sequenceLag = Long.compare(right.sequenceLag(), left.sequenceLag());
        if (sequenceLag != 0) {
            return sequenceLag;
        }
        int pendingSnapshots = Integer.compare(right.pendingSnapshotCount(), left.pendingSnapshotCount());
        if (pendingSnapshots != 0) {
            return pendingSnapshots;
        }
        return left.consumerId().compareTo(right.consumerId());
    }

    private static int syncStatusPriority(MediaMemorySnapshotSyncStatusResponse status) {
        return status.attention().priority();
    }

    static MediaMemorySnapshotSyncRunHint recommendedStatusRun(
            List<MediaMemorySnapshotSyncStatusResponse> statuses) {
        return statuses.stream()
                .map(MediaSyncStatusAggregates::recommendedStatusRun)
                .filter(hint -> hint != null)
                .findFirst()
                .orElse(null);
    }

    static MediaMemorySnapshotSyncRunHint recommendedStatusRun(MediaMemorySnapshotSyncStatusResponse status) {
        if (status.activeRun().inProgress() || !status.nextRun().shouldRun()) {
            return null;
        }
        if (status.failure().hasFailure()) {
            if (!status.failure().retryReady()) {
                return null;
            }
            return new MediaMemorySnapshotSyncRunHint(
                    true,
                    true,
                    "POST",
                    MEMORY_SYNC_RETRY_PATH,
                    status.consumerId(),
                    status.checkpointSequence(),
                    status.nextRun().limit());
        }
        return status.nextRun();
    }

    static MediaMemorySnapshotSyncStatusesSummary syncStatusesSummary(
            List<MediaMemorySnapshotSyncStatusResponse> statuses) {
        int healthyCount = 0;
        int pendingCount = 0;
        int failedCount = 0;
        int activeRunCount = 0;
        int overdueRunCount = 0;
        int retryReadyCount = 0;
        int escalationRecommendedCount = 0;
        int totalPendingEventCount = 0;
        int totalPendingSnapshotCount = 0;
        long totalSequenceLag = 0L;
        for (MediaMemorySnapshotSyncStatusResponse status : statuses) {
            if (SYNC_STATE_HEALTHY.equals(status.syncState())) {
                healthyCount++;
            } else if (SYNC_STATE_PENDING.equals(status.syncState())) {
                pendingCount++;
            } else if (SYNC_STATE_FAILED.equals(status.syncState())) {
                failedCount++;
            }
            if (status.activeRun().inProgress()) {
                activeRunCount++;
            }
            if (status.activeRun().overdue()) {
                overdueRunCount++;
            }
            if (status.failure().retryReady()) {
                retryReadyCount++;
            }
            if (status.failure().escalationRecommended()) {
                escalationRecommendedCount++;
            }
            totalPendingEventCount += status.pendingEventCount();
            totalPendingSnapshotCount += status.pendingSnapshotCount();
            totalSequenceLag += status.sequenceLag();
        }
        return new MediaMemorySnapshotSyncStatusesSummary(
                healthyCount,
                pendingCount,
                failedCount,
                activeRunCount,
                overdueRunCount,
                retryReadyCount,
                escalationRecommendedCount,
                totalPendingEventCount,
                totalPendingSnapshotCount,
                totalSequenceLag);
    }

    static String syncOpsHealth(
            MediaMemorySnapshotSyncStatusesHeadline headline,
            MediaMemorySnapshotSyncActiveDispatch activeDispatch,
            MediaMemorySnapshotSyncRunHistorySummary runSummary,
            MediaMemorySnapshotSyncDispatchHistorySummary dispatchSummary) {
        if (headline != null && ATTENTION_LEVEL_CRITICAL.equals(headline.level())) {
            return ATTENTION_LEVEL_CRITICAL;
        }
        if (activeDispatch != null && activeDispatch.inProgress()) {
            return ATTENTION_LEVEL_WAITING;
        }
        if (headline != null && ATTENTION_LEVEL_WAITING.equals(headline.level())) {
            return ATTENTION_LEVEL_WAITING;
        }
        if (headline != null && ATTENTION_LEVEL_WARNING.equals(headline.level())) {
            return ATTENTION_LEVEL_WARNING;
        }
        if (dispatchSummary != null
                && DISPATCH_HISTORY_OUTCOME_FAILED.equals(dispatchSummary.latestOutcome())) {
            return ATTENTION_LEVEL_WARNING;
        }
        if (runSummary != null && PERFORMANCE_HEALTH_SLOW.equals(runSummary.performanceHealth())) {
            return PERFORMANCE_HEALTH_SLOW;
        }
        if (dispatchSummary != null && PERFORMANCE_HEALTH_SLOW.equals(dispatchSummary.performanceHealth())) {
            return PERFORMANCE_HEALTH_SLOW;
        }
        if (headline != null && ATTENTION_LEVEL_WORK.equals(headline.level())) {
            return ATTENTION_LEVEL_WORK;
        }
        return SYNC_STATE_HEALTHY;
    }

    static String syncOpsRecommendedAction(
            MediaMemorySnapshotSyncStatusesHeadline headline,
            MediaMemorySnapshotSyncActiveDispatch activeDispatch) {
        if (activeDispatch != null && activeDispatch.inProgress()) {
            return ACTIVE_DISPATCH_ACTION_WAIT;
        }
        return headline == null ? SYNC_ACTION_NONE : headline.recommendedAction();
    }
}
