package tech.kayys.jezaku.memory;

import static io.restassured.RestAssured.given;
import static org.hamcrest.Matchers.hasSize;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

import io.quarkus.test.junit.QuarkusTest;
import io.restassured.response.Response;
import org.junit.jupiter.api.Test;

import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;

/** The HTTP shape of the paged feed: a plain array, with the next cursor in a response header. */
@QuarkusTest
class MemoryFeedPagingResourceTest {
    @Test
    void theBodyStaysAnArrayAndTheNextCursorTravelsInAHeader() {
        List<String> seen = new ArrayList<>();
        String cursor = null;
        int pages = 0;
        do {
            var request = given().queryParam("limit", 1);
            if (cursor != null) {
                request = request.queryParam("cursor", cursor);
            }
            Response response = request.when().get("/memories/feed");
            response.then().statusCode(200);
            List<String> ids = response.jsonPath().getList("id");
            assertTrue(ids.size() <= 1);
            seen.addAll(ids);
            cursor = response.getHeader("X-Next-Cursor");
            pages++;
            assertTrue(pages < 1_000, "paging did not terminate");
        } while (cursor != null);

        assertTrue(seen.size() >= 2, "the seeded feed should span more than one page of one");
        assertEquals(seen.size(), new HashSet<>(seen).size(), "a memory was served twice");
    }

    @Test
    void badLimitsAndCursorsAreRejected() {
        given().queryParam("limit", 0).when().get("/memories/feed").then().statusCode(400);
        given().queryParam("limit", 101).when().get("/memories/feed").then().statusCode(400);
        given().queryParam("cursor", "garbage").when().get("/memories/feed").then().statusCode(400);
    }

    @Test
    void withoutParametersTheFeedIsStillAnArray() {
        given().when().get("/memories/feed").then().statusCode(200).body("$", hasSize(org.hamcrest.Matchers.greaterThan(0)));
    }
}
