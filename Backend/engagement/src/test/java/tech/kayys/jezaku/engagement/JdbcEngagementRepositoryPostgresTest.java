package tech.kayys.jezaku.engagement;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

import io.quarkus.test.common.QuarkusTestResource;
import io.quarkus.test.junit.QuarkusTest;
import jakarta.inject.Inject;
import org.junit.jupiter.api.Test;
import tech.kayys.jezaku.engagement.EngagementDtos.BookmarkRequest;
import tech.kayys.jezaku.engagement.EngagementDtos.ReactionRequest;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;

/**
 * Exercises the PostgreSQL engagement store, its Flyway migration and the store selection against a real database,
 * including concurrent reactions and bookmarks of the same user.
 */
@QuarkusTest
// Without restrictToAnnotatedClass the container's datasource settings would reach every @QuarkusTest in this
// module and defeat the datasource-free tests.
@QuarkusTestResource(value = PostgresEngagementTestResource.class, restrictToAnnotatedClass = true)
class JdbcEngagementRepositoryPostgresTest {
    private static final Instant NOW = Instant.now().truncatedTo(ChronoUnit.MILLIS);

    @Inject
    EngagementRepository repository;

    @Inject
    JdbcEngagementRepository jdbcRepository;

    @Inject
    EngagementService service;

    private static String id(String prefix) {
        return prefix + "_" + UUID.randomUUID().toString().substring(0, 8);
    }

    private static CommentRecord comment(String commentId, String target, String body, Instant createdAt) {
        return new CommentRecord(commentId, "user_author", "memory", target, body, "active", createdAt, createdAt);
    }

    @Test
    void storeIsTheDatabaseStoreAndDemoEngagementIsNotWrittenToIt() {
        // The injected store is a client proxy, so only behaviour tells the stores apart: a row written through
        // it must be visible to the JDBC store, which an in-memory store would not satisfy.
        String target = id("memory_probe");
        repository.upsertReaction("user_probe", "memory", target, "like", NOW);

        assertEquals("like", jdbcRepository.findReaction("user_probe", "memory", target).reaction());
        assertNull(jdbcRepository.findComment("comment_seed_courtyard"));
        assertEquals(Map.of(), jdbcRepository.countReactions("memory", "memory_seed_courtyard"));
        assertEquals(List.of(), jdbcRepository.findBookmarksByUser("user_current"));
    }

    @Test
    void reactingAgainReplacesTheReactionAndKeepsTheCreationTime() {
        String user = id("user");
        String target = id("memory");

        ReactionRecord first = repository.upsertReaction(user, "memory", target, "like", NOW);
        ReactionRecord second = repository.upsertReaction(user, "memory", target, "love", NOW.plusSeconds(30));

        assertEquals(new ReactionRecord(user, "memory", target, "like", NOW, NOW), first);
        assertEquals(new ReactionRecord(user, "memory", target, "love", NOW, NOW.plusSeconds(30)), second);
        assertEquals(second, repository.findReaction(user, "memory", target));
        assertNull(repository.findReaction(user, "memory", id("memory_other")));

        repository.deleteReaction(user, "memory", target);
        assertNull(repository.findReaction(user, "memory", target));
        repository.deleteReaction(user, "memory", target);
    }

    @Test
    void reactionsAreCountedPerKindAndTarget() {
        String target = id("event");
        repository.upsertReaction(id("u"), "event", target, "like", NOW);
        repository.upsertReaction(id("u"), "event", target, "like", NOW);
        repository.upsertReaction(id("u"), "event", target, "cheer", NOW);
        repository.upsertReaction(id("u"), "memory", target, "wow", NOW);

        assertEquals(Map.of("like", 2, "cheer", 1), repository.countReactions("event", target));
        assertEquals(Map.of("wow", 1), repository.countReactions("memory", target));
        assertEquals(Map.of(), repository.countReactions("event", id("event_none")));
    }

    @Test
    void commentsRoundTripAreListedOldestFirstAndHiddenOnceDeleted() {
        String target = id("memory");
        CommentRecord late = comment(id("comment_b"), target, "second \u00e9\u00e8 \ud83d\ude00", NOW.plusSeconds(10));
        CommentRecord early = comment(id("comment_a"), target, "first", NOW);
        repository.saveComment(late);
        repository.saveComment(early);
        repository.saveComment(comment(id("comment_other"), id("memory_other"), "elsewhere", NOW));

        assertEquals(late, repository.findComment(late.commentId()));
        assertNull(repository.findComment(id("comment_missing")));
        assertEquals(List.of(early, late), repository.findActiveComments("memory", target));
        assertEquals(2, repository.countActiveComments("memory", target));

        assertTrue(repository.markCommentDeleted(early.commentId(), NOW.plusSeconds(20)));
        assertFalse(repository.markCommentDeleted(early.commentId(), NOW.plusSeconds(30)));
        assertFalse(repository.markCommentDeleted(id("comment_missing"), NOW));

        assertEquals(List.of(late), repository.findActiveComments("memory", target));
        assertEquals(1, repository.countActiveComments("memory", target));
        CommentRecord deleted = repository.findComment(early.commentId());
        assertEquals("deleted", deleted.status());
        assertEquals(NOW.plusSeconds(20), deleted.updatedAt());
        assertEquals("first", deleted.body());
    }

    @Test
    void bookmarksKeepTheirCreationTimeAreCountedAndListedNewestFirst() {
        String user = id("user");
        String older = id("memory_old");
        String newer = id("event_new");
        repository.upsertBookmark(user, "memory", older, NOW);
        repository.upsertBookmark(user, "event", newer, NOW.plusSeconds(60));
        BookmarkRecord again = repository.upsertBookmark(user, "memory", older, NOW.plusSeconds(120));
        repository.upsertBookmark(id("other_user"), "memory", older, NOW);

        assertEquals(new BookmarkRecord(user, "memory", older, NOW, NOW.plusSeconds(120)), again);
        assertEquals(List.of(newer, older),
                repository.findBookmarksByUser(user).stream().map(BookmarkRecord::targetId).toList());
        assertTrue(repository.isBookmarked(user, "memory", older));
        assertFalse(repository.isBookmarked(user, "memory", newer));
        assertEquals(2, repository.countBookmarks("memory", older));

        repository.deleteBookmark(user, "memory", older);
        assertFalse(repository.isBookmarked(user, "memory", older));
        assertEquals(1, repository.countBookmarks("memory", older));
        assertEquals(List.of(), repository.findBookmarksByUser(id("nobody")));
    }

    @Test
    void concurrentReactionsAndBookmarksOfOneUserLeaveExactlyOneRow() throws Exception {
        String user = id("user_race");
        String target = id("memory_race");
        int threads = 8;
        CountDownLatch start = new CountDownLatch(1);
        ExecutorService pool = Executors.newFixedThreadPool(threads);
        try {
            List<Future<?>> futures = new ArrayList<>();
            String[] kinds = {"like", "love", "wow", "cheer"};
            for (int i = 0; i < threads; i++) {
                String kind = kinds[i % kinds.length];
                futures.add(pool.submit(() -> {
                    start.await();
                    repository.upsertReaction(user, "memory", target, kind, NOW);
                    repository.upsertBookmark(user, "memory", target, NOW);
                    return null;
                }));
            }
            start.countDown();
            for (Future<?> future : futures) {
                future.get();
            }
        } finally {
            pool.shutdownNow();
        }

        assertEquals(1, repository.countReactions("memory", target).values().stream().mapToInt(i -> i).sum());
        assertEquals(1, repository.countBookmarks("memory", target));
    }

    @Test
    void serviceSummaryCountsThroughTheDatabase() {
        String user = id("user_svc");
        String other = id("user_svc2");
        String target = id("memory_svc");

        service.react(new ReactionRequest(user, "memory", target, "like")).await().indefinitely();
        service.react(new ReactionRequest(other, "memory", target, "love")).await().indefinitely();
        // Changing the reaction replaces it instead of adding a second one.
        service.react(new ReactionRequest(user, "memory", target, "wow")).await().indefinitely();
        service.bookmark(new BookmarkRequest(user, "memory", target)).await().indefinitely();
        repository.saveComment(comment(id("comment"), target, "nice", NOW));

        var summary = service.summary("memory", target, user).await().indefinitely();
        assertEquals(2, summary.totalReactions());
        assertEquals(1, summary.reactionCounts().get("wow"));
        assertEquals(1, summary.reactionCounts().get("love"));
        assertEquals(0, summary.reactionCounts().get("like"));
        assertEquals(1, summary.commentCount());
        assertEquals(1, summary.bookmarkCount());
        assertTrue(summary.viewerBookmarked());
        assertEquals("wow", summary.viewerReaction());
    }
}
