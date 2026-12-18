package tech.kayys.jezaku.media;

import io.quarkus.test.junit.QuarkusTest;
import org.junit.jupiter.api.Test;
import tech.kayys.jezaku.auth.JwtTokens;

import java.nio.charset.StandardCharsets;
import java.time.Instant;

import static io.restassured.RestAssured.given;

@QuarkusTest
class MediaModerationQueueAuthTest {
    private static final byte[] USER_SECRET =
            "test-only-insecure-secret-0123456789abcdef".getBytes(StandardCharsets.UTF_8);

    private static String user(String userId) {
        Instant now = Instant.now();
        return "Bearer " + JwtTokens.issue(USER_SECRET,
                new JwtTokens.Claims(userId, "session_test", now, now.plusSeconds(300)));
    }

    @Test
    void aSignedInUserCannotReadTheModerationQueue() {
        given().header("Authorization", user("user_1"))
                .when().get("/media/moderation/queue")
                .then().statusCode(403);
    }

    @Test
    void aSignedInUserCannotApproveMedia_notEvenTheirOwn() {
        given().header("Authorization", user("user_current"))
                .contentType("application/json")
                .body("{\"reviewerId\":\"user_current\",\"moderationStatus\":\"approved\",\"reason\":\"mine\"}")
                .when().put("/media/media_seed_pending/moderation")
                .then().statusCode(403);
    }

    @Test
    void aSignedInUserCannotReadAModerationHistory() {
        given().header("Authorization", user("user_current"))
                .when().get("/media/media_seed_pending/moderation?reviewerId=user_current")
                .then().statusCode(403);
    }
}
