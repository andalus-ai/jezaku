package tech.kayys.jezaku.engagement;

import jakarta.enterprise.context.ApplicationScoped;
import jakarta.enterprise.inject.Typed;

import java.time.Instant;
import java.util.Comparator;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

@ApplicationScoped
@Typed(InMemoryEngagementRepository.class)
public class InMemoryEngagementRepository implements EngagementRepository {
    private final Map<String, ReactionRecord> reactions = new ConcurrentHashMap<>();
    private final Map<String, CommentRecord> comments = new ConcurrentHashMap<>();
    private final Map<String, BookmarkRecord> bookmarks = new ConcurrentHashMap<>();

    @Override
    public ReactionRecord upsertReaction(String userId, String targetType, String targetId, String reaction,
            Instant now) {
        return reactions.merge(key(userId, targetType, targetId),
                new ReactionRecord(userId, targetType, targetId, reaction, now, now),
                (existing, added) -> new ReactionRecord(userId, targetType, targetId, reaction,
                        existing.createdAt(), now));
    }

    @Override
    public void deleteReaction(String userId, String targetType, String targetId) {
        reactions.remove(key(userId, targetType, targetId));
    }

    @Override
    public ReactionRecord findReaction(String userId, String targetType, String targetId) {
        return reactions.get(key(userId, targetType, targetId));
    }

    @Override
    public Map<String, Integer> countReactions(String targetType, String targetId) {
        Map<String, Integer> counts = new HashMap<>();
        reactions.values().stream()
                .filter(record -> record.targetType().equals(targetType) && record.targetId().equals(targetId))
                .forEach(record -> counts.merge(record.reaction(), 1, Integer::sum));
        return counts;
    }

    @Override
    public void saveComment(CommentRecord comment) {
        comments.put(comment.commentId(), comment);
    }

    @Override
    public CommentRecord findComment(String commentId) {
        return comments.get(commentId);
    }

    @Override
    public boolean markCommentDeleted(String commentId, Instant updatedAt) {
        boolean[] changed = {false};
        comments.computeIfPresent(commentId, (id, comment) -> {
            if (!"active".equals(comment.status())) {
                return comment;
            }
            changed[0] = true;
            return new CommentRecord(comment.commentId(), comment.userId(), comment.targetType(),
                    comment.targetId(), comment.body(), "deleted", comment.createdAt(), updatedAt);
        });
        return changed[0];
    }

    @Override
    public List<CommentRecord> findActiveComments(String targetType, String targetId) {
        return comments.values().stream()
                .filter(comment -> comment.targetType().equals(targetType) && comment.targetId().equals(targetId))
                .filter(comment -> "active".equals(comment.status()))
                .sorted(Comparator.comparing(CommentRecord::createdAt).thenComparing(CommentRecord::commentId))
                .toList();
    }

    @Override
    public int countActiveComments(String targetType, String targetId) {
        return findActiveComments(targetType, targetId).size();
    }

    @Override
    public BookmarkRecord upsertBookmark(String userId, String targetType, String targetId, Instant now) {
        return bookmarks.merge(key(userId, targetType, targetId),
                new BookmarkRecord(userId, targetType, targetId, now, now),
                (existing, added) -> new BookmarkRecord(userId, targetType, targetId, existing.createdAt(), now));
    }

    @Override
    public void deleteBookmark(String userId, String targetType, String targetId) {
        bookmarks.remove(key(userId, targetType, targetId));
    }

    @Override
    public boolean isBookmarked(String userId, String targetType, String targetId) {
        return bookmarks.containsKey(key(userId, targetType, targetId));
    }

    @Override
    public int countBookmarks(String targetType, String targetId) {
        return (int) bookmarks.values().stream()
                .filter(bookmark -> bookmark.targetType().equals(targetType) && bookmark.targetId().equals(targetId))
                .count();
    }

    @Override
    public List<BookmarkRecord> findBookmarksByUser(String userId) {
        return bookmarks.values().stream()
                .filter(bookmark -> bookmark.userId().equals(userId))
                .sorted(Comparator.comparing(BookmarkRecord::createdAt).reversed()
                        .thenComparing(BookmarkRecord::targetType)
                        .thenComparing(BookmarkRecord::targetId))
                .toList();
    }

    private static String key(String userId, String targetType, String targetId) {
        return userId + "|" + targetType + "|" + targetId;
    }
}
