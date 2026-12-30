package tech.kayys.jezaku.engagement;

import io.smallrye.mutiny.Uni;
import io.smallrye.mutiny.infrastructure.Infrastructure;
import jakarta.annotation.PostConstruct;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.inject.Inject;
import jakarta.ws.rs.BadRequestException;
import jakarta.ws.rs.ForbiddenException;
import jakarta.ws.rs.NotFoundException;
import org.eclipse.microprofile.config.inject.ConfigProperty;
import tech.kayys.jezaku.engagement.EngagementDtos.BookmarkListResponse;
import tech.kayys.jezaku.engagement.EngagementDtos.BookmarkRequest;
import tech.kayys.jezaku.engagement.EngagementDtos.BookmarkResponse;
import tech.kayys.jezaku.engagement.EngagementDtos.CommentCreateRequest;
import tech.kayys.jezaku.engagement.EngagementDtos.CommentListResponse;
import tech.kayys.jezaku.engagement.EngagementDtos.CommentResponse;
import tech.kayys.jezaku.engagement.EngagementDtos.EngagementSummaryResponse;
import tech.kayys.jezaku.engagement.EngagementDtos.ReactionRequest;
import tech.kayys.jezaku.engagement.EngagementDtos.ReactionResponse;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;

import static tech.kayys.jezaku.taxonomy.JezakuTargetTypes.ENGAGEABLE_TARGET_TYPES;
import static tech.kayys.jezaku.validation.TextParams.optionalTrim;
import static tech.kayys.jezaku.validation.TextParams.requireChoice;
import static tech.kayys.jezaku.validation.TextParams.requireText;
import static tech.kayys.jezaku.validation.TextParams.requireTextMaxLength;

@ApplicationScoped
public class EngagementService {
    private static final Set<String> REACTIONS = Set.of("like", "love", "wow", "cheer");
    private static final int MAX_COMMENT_LENGTH = 500;

    @Inject
    EngagementRepository repository;

    /**
     * Demo engagement is loaded unless {@code jezaku.engagement.seed-demo-data} says otherwise. When it is not set it
     * goes only into the in-memory store: a real database must not receive demo reactions and comments on every start.
     */
    @ConfigProperty(name = "jezaku.engagement.seed-demo-data")
    Optional<Boolean> seedDemoData;

    @ConfigProperty(name = "quarkus.datasource.active", defaultValue = "false")
    boolean databaseActive;

    /** Friends-only rules for comments on photo frames; absent when the service is built without CDI. */
    @Inject
    FrameCommentAccess frameAccess;

    @PostConstruct
    void initialize() {
        if (seedDemoData.orElse(!databaseActive)) {
            seed();
        }
    }

    public Uni<ReactionResponse> react(ReactionRequest request) {
        return Uni.createFrom().item(() -> {
            validateReaction(request);
            Instant now = now();
            String userId = requireText(request.userId(), "userId");
            String targetType = normalizeTargetType(request.targetType());
            String targetId = requireText(request.targetId(), "targetId");
            String reaction = normalizeReaction(request.reaction());
            return toResponse(repository.upsertReaction(userId, targetType, targetId, reaction, now));
        });
    }

    public Uni<Void> removeReaction(String userId, String targetType, String targetId) {
        return Uni.createFrom().item(() -> {
            repository.deleteReaction(
                    requireText(userId, "userId"),
                    normalizeTargetType(targetType),
                    requireText(targetId, "targetId"));
            return null;
        });
    }

    public Uni<CommentResponse> comment(CommentCreateRequest request) {
        return blockingWhenFrame(request == null ? null : request.targetType(), Uni.createFrom().item(() -> {
            validateComment(request);
            if (framesApply(request.targetType())) {
                frameAccess.requireMayComment(request.userId().trim(), request.targetId().trim());
            }
            Instant now = now();
            CommentRecord record = new CommentRecord(
                    "comment_" + UUID.randomUUID(),
                    requireText(request.userId(), "userId"),
                    normalizeTargetType(request.targetType()),
                    requireText(request.targetId(), "targetId"),
                    normalizeComment(request.body()),
                    "active",
                    now,
                    now);
            repository.saveComment(record);
            return toResponse(record);
        }));
    }

    public Uni<CommentListResponse> comments(String targetType, String targetId) {
        return comments(targetType, targetId, null);
    }

    /** {@code viewerId} is the caller; for a photo frame it decides which comments are visible. */
    public Uni<CommentListResponse> comments(String targetType, String targetId, String viewerId) {
        return blockingWhenFrame(targetType, Uni.createFrom().item(() -> {
            String normalizedTargetType = normalizeTargetType(targetType);
            String normalizedTargetId = requireText(targetId, "targetId");
            List<CommentResponse> result = repository.findActiveComments(normalizedTargetType, normalizedTargetId)
                    .stream()
                    .map(this::toResponse)
                    .toList();
            if (framesApply(normalizedTargetType)) {
                result = frameAccess.visibleComments(viewerId, normalizedTargetId, result);
            }
            return new CommentListResponse(normalizedTargetType, normalizedTargetId, result.size(), result);
        }));
    }

    private boolean framesApply(String targetType) {
        return frameAccess != null && frameAccess.applies(normalizeTargetType(targetType));
    }

    /** Frame checks call other services, so they must not run on the event loop. */
    private <T> Uni<T> blockingWhenFrame(String targetType, Uni<T> work) {
        boolean frame = targetType != null && "memory".equalsIgnoreCase(targetType.trim()) && frameAccess != null;
        return frame ? work.runSubscriptionOn(Infrastructure.getDefaultWorkerPool()) : work;
    }

    public Uni<Void> deleteComment(String commentId, String userId) {
        return Uni.createFrom().item(() -> {
            CommentRecord comment = requireComment(commentId);
            String normalizedUserId = requireText(userId, "userId");
            if (!comment.userId().equals(normalizedUserId)) {
                throw new ForbiddenException("Comment author mismatch");
            }
            // False when another request deleted it first: the comment is gone either way.
            repository.markCommentDeleted(comment.commentId(), now());
            return null;
        });
    }

    public Uni<BookmarkResponse> bookmark(BookmarkRequest request) {
        return Uni.createFrom().item(() -> {
            validateBookmark(request);
            Instant now = now();
            String userId = requireText(request.userId(), "userId");
            String targetType = normalizeTargetType(request.targetType());
            String targetId = requireText(request.targetId(), "targetId");
            return toResponse(repository.upsertBookmark(userId, targetType, targetId, now));
        });
    }

    public Uni<Void> removeBookmark(String userId, String targetType, String targetId) {
        return Uni.createFrom().item(() -> {
            repository.deleteBookmark(
                    requireText(userId, "userId"),
                    normalizeTargetType(targetType),
                    requireText(targetId, "targetId"));
            return null;
        });
    }

    public Uni<BookmarkListResponse> bookmarks(String userId) {
        return Uni.createFrom().item(() -> {
            String normalizedUserId = requireText(userId, "userId");
            List<BookmarkResponse> result = repository.findBookmarksByUser(normalizedUserId).stream()
                    .map(this::toResponse)
                    .toList();
            return new BookmarkListResponse(normalizedUserId, result.size(), result);
        });
    }

    public Uni<EngagementSummaryResponse> summary(String targetType, String targetId, String viewerId) {
        return Uni.createFrom().item(() -> {
            String normalizedTargetType = normalizeTargetType(targetType);
            String normalizedTargetId = requireText(targetId, "targetId");
            String normalizedViewerId = optionalTrim(viewerId, "");
            Map<String, Integer> reactionCounts = reactionCounts(normalizedTargetType, normalizedTargetId);
            String viewerReaction = normalizedViewerId.isEmpty()
                    ? ""
                    : reactionOf(normalizedViewerId, normalizedTargetType, normalizedTargetId);
            int commentCount = repository.countActiveComments(normalizedTargetType, normalizedTargetId);
            int bookmarkCount = repository.countBookmarks(normalizedTargetType, normalizedTargetId);
            boolean viewerBookmarked = !normalizedViewerId.isEmpty()
                    && repository.isBookmarked(normalizedViewerId, normalizedTargetType, normalizedTargetId);
            return new EngagementSummaryResponse(
                    normalizedTargetType,
                    normalizedTargetId,
                    reactionCounts.values().stream().mapToInt(Integer::intValue).sum(),
                    reactionCounts,
                    commentCount,
                    bookmarkCount,
                    !viewerReaction.isEmpty(),
                    viewerReaction,
                    viewerBookmarked);
        });
    }

    private void seed() {
        Instant now = now();
        addReaction(new ReactionRecord(
                "user_current",
                "memory",
                "memory_seed_courtyard",
                "like",
                now.minusSeconds(600),
                now.minusSeconds(590)));
        addReaction(new ReactionRecord(
                "user_rooftop",
                "memory",
                "memory_seed_courtyard",
                "love",
                now.minusSeconds(560),
                now.minusSeconds(550)));
        addReaction(new ReactionRecord(
                "user_current",
                "event",
                "event_seed_market",
                "cheer",
                now.minusSeconds(520),
                now.minusSeconds(510)));
        repository.saveComment(new CommentRecord(
                "comment_seed_courtyard",
                "user_rooftop",
                "memory",
                "memory_seed_courtyard",
                "The light trail is still visible from the upper path.",
                "active",
                now.minusSeconds(500),
                now.minusSeconds(490)));
        addBookmark(new BookmarkRecord(
                "user_current",
                "memory",
                "memory_seed_courtyard",
                now.minusSeconds(480),
                now.minusSeconds(470)));
        addBookmark(new BookmarkRecord(
                "user_current",
                "event",
                "event_seed_market",
                now.minusSeconds(460),
                now.minusSeconds(450)));
    }

    private void addReaction(ReactionRecord record) {
        repository.upsertReaction(record.userId(), record.targetType(), record.targetId(), record.reaction(),
                record.createdAt());
    }

    private void addBookmark(BookmarkRecord record) {
        repository.upsertBookmark(record.userId(), record.targetType(), record.targetId(), record.createdAt());
    }

    private void validateReaction(ReactionRequest request) {
        if (request == null) {
            throw new BadRequestException("Request body is required");
        }
        requireText(request.userId(), "userId");
        normalizeTargetType(request.targetType());
        requireText(request.targetId(), "targetId");
        normalizeReaction(request.reaction());
    }

    private void validateComment(CommentCreateRequest request) {
        if (request == null) {
            throw new BadRequestException("Request body is required");
        }
        requireText(request.userId(), "userId");
        normalizeTargetType(request.targetType());
        requireText(request.targetId(), "targetId");
        normalizeComment(request.body());
    }

    private void validateBookmark(BookmarkRequest request) {
        if (request == null) {
            throw new BadRequestException("Request body is required");
        }
        requireText(request.userId(), "userId");
        normalizeTargetType(request.targetType());
        requireText(request.targetId(), "targetId");
    }

    private CommentRecord requireComment(String commentId) {
        String normalizedCommentId = requireText(commentId, "commentId");
        CommentRecord comment = repository.findComment(normalizedCommentId);
        if (comment == null || "deleted".equals(comment.status())) {
            throw new NotFoundException("Comment not found: " + normalizedCommentId);
        }
        return comment;
    }

    private Map<String, Integer> reactionCounts(String targetType, String targetId) {
        Map<String, Integer> result = new LinkedHashMap<>();
        for (String reaction : List.of("like", "love", "wow", "cheer")) {
            result.put(reaction, 0);
        }
        repository.countReactions(targetType, targetId)
                .forEach((reaction, total) -> result.merge(reaction, total, Integer::sum));
        return result;
    }

    private String reactionOf(String userId, String targetType, String targetId) {
        ReactionRecord record = repository.findReaction(userId, targetType, targetId);
        return record == null ? "" : record.reaction();
    }

    private ReactionResponse toResponse(ReactionRecord record) {
        return new ReactionResponse(
                record.userId(),
                record.targetType(),
                record.targetId(),
                record.reaction(),
                record.createdAt(),
                record.updatedAt());
    }

    private CommentResponse toResponse(CommentRecord record) {
        return new CommentResponse(
                record.commentId(),
                record.userId(),
                record.targetType(),
                record.targetId(),
                record.body(),
                record.status(),
                record.createdAt(),
                record.updatedAt());
    }

    private BookmarkResponse toResponse(BookmarkRecord record) {
        return new BookmarkResponse(
                record.userId(),
                record.targetType(),
                record.targetId(),
                record.createdAt(),
                record.updatedAt());
    }

    private String normalizeTargetType(String value) {
        return requireChoice(value, ENGAGEABLE_TARGET_TYPES, "targetType");
    }

    private String normalizeReaction(String value) {
        return requireChoice(value, REACTIONS, "reaction");
    }

    private String normalizeComment(String value) {
        return requireTextMaxLength(value, "body", MAX_COMMENT_LENGTH);
    }

    private static Instant now() {
        // The database keeps microseconds; keeping them here makes what we answer equal to what is stored.
        return Instant.now().truncatedTo(ChronoUnit.MICROS);
    }
}
