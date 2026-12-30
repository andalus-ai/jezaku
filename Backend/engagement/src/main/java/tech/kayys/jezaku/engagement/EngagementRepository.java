package tech.kayys.jezaku.engagement;

import java.time.Instant;
import java.util.List;
import java.util.Map;

/**
 * Storage for reactions, comments and bookmarks. Reads are scoped to one target or one user, and counts are computed by
 * the store, so a database-backed store never has to hand the whole data set to the service. Setting a reaction or a
 * bookmark is one atomic upsert, so concurrent requests cannot create duplicates or lose the original creation time.
 */
interface EngagementRepository {
    /** Sets the user's reaction to the target (replacing an earlier one) and returns the stored record. */
    ReactionRecord upsertReaction(String userId, String targetType, String targetId, String reaction, Instant now);

    void deleteReaction(String userId, String targetType, String targetId);

    /** The user's reaction to the target, or {@code null}. */
    ReactionRecord findReaction(String userId, String targetType, String targetId);

    /** Number of reactions per kind; kinds nobody used are absent. */
    Map<String, Integer> countReactions(String targetType, String targetId);

    void saveComment(CommentRecord comment);

    CommentRecord findComment(String commentId);

    /**
     * Marks an active comment as deleted.
     *
     * @return {@code false} if the comment does not exist or was already deleted
     */
    boolean markCommentDeleted(String commentId, Instant updatedAt);

    /** Active comments on the target, oldest first. */
    List<CommentRecord> findActiveComments(String targetType, String targetId);

    int countActiveComments(String targetType, String targetId);

    /** Bookmarks the target for the user (keeping an earlier creation time) and returns the stored record. */
    BookmarkRecord upsertBookmark(String userId, String targetType, String targetId, Instant now);

    void deleteBookmark(String userId, String targetType, String targetId);

    boolean isBookmarked(String userId, String targetType, String targetId);

    int countBookmarks(String targetType, String targetId);

    /** The user's bookmarks, newest first. */
    List<BookmarkRecord> findBookmarksByUser(String userId);
}
