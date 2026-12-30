package tech.kayys.jezaku.engagement;

import org.junit.jupiter.api.Test;

import java.time.Instant;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

class InMemoryEngagementRepositoryTest {
    private static final Instant NOW = Instant.parse("2026-05-30T00:00:00Z");

    @Test
    void reactingAgainReplacesTheReactionAndKeepsTheCreationTime() {
        InMemoryEngagementRepository repository = new InMemoryEngagementRepository();

        ReactionRecord first = repository.upsertReaction("u1", "memory", "m1", "like", NOW);
        ReactionRecord second = repository.upsertReaction("u1", "memory", "m1", "love", NOW.plusSeconds(30));
        repository.upsertReaction("u2", "memory", "m1", "love", NOW);

        assertEquals(NOW, first.createdAt());
        assertEquals(new ReactionRecord("u1", "memory", "m1", "love", NOW, NOW.plusSeconds(30)), second);
        assertEquals(second, repository.findReaction("u1", "memory", "m1"));
        assertEquals(Map.of("love", 2), repository.countReactions("memory", "m1"));

        repository.deleteReaction("u1", "memory", "m1");
        assertNull(repository.findReaction("u1", "memory", "m1"));
        assertEquals(Map.of("love", 1), repository.countReactions("memory", "m1"));
        assertEquals(Map.of(), repository.countReactions("memory", "other"));
    }

    @Test
    void deletedCommentsAreHiddenAndCannotBeDeletedTwice() {
        InMemoryEngagementRepository repository = new InMemoryEngagementRepository();
        repository.saveComment(comment("c2", "second", NOW.plusSeconds(10)));
        repository.saveComment(comment("c1", "first", NOW));
        repository.saveComment(new CommentRecord("c3", "u1", "memory", "m2", "other target", "active", NOW, NOW));

        assertEquals(List.of("c1", "c2"),
                repository.findActiveComments("memory", "m1").stream().map(CommentRecord::commentId).toList());
        assertEquals(2, repository.countActiveComments("memory", "m1"));

        assertTrue(repository.markCommentDeleted("c1", NOW.plusSeconds(20)));
        assertFalse(repository.markCommentDeleted("c1", NOW.plusSeconds(30)));
        assertFalse(repository.markCommentDeleted("missing", NOW));
        assertEquals(List.of("c2"),
                repository.findActiveComments("memory", "m1").stream().map(CommentRecord::commentId).toList());
        assertEquals("deleted", repository.findComment("c1").status());
    }

    @Test
    void bookmarksKeepTheirCreationTimeAndAreListedNewestFirst() {
        InMemoryEngagementRepository repository = new InMemoryEngagementRepository();
        repository.upsertBookmark("u1", "memory", "old", NOW);
        repository.upsertBookmark("u1", "event", "new", NOW.plusSeconds(60));
        BookmarkRecord again = repository.upsertBookmark("u1", "memory", "old", NOW.plusSeconds(120));

        assertEquals(NOW, again.createdAt());
        assertEquals(NOW.plusSeconds(120), again.updatedAt());
        assertEquals(List.of("new", "old"),
                repository.findBookmarksByUser("u1").stream().map(BookmarkRecord::targetId).toList());
        assertTrue(repository.isBookmarked("u1", "memory", "old"));
        assertFalse(repository.isBookmarked("u2", "memory", "old"));
        assertEquals(1, repository.countBookmarks("memory", "old"));

        repository.deleteBookmark("u1", "memory", "old");
        assertEquals(0, repository.countBookmarks("memory", "old"));
    }

    private static CommentRecord comment(String id, String body, Instant createdAt) {
        return new CommentRecord(id, "u1", "memory", "m1", body, "active", createdAt, createdAt);
    }
}
