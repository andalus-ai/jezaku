package tech.kayys.jezaku.memory;

import static io.restassured.RestAssured.given;
import static org.hamcrest.Matchers.nullValue;

import io.quarkus.test.junit.QuarkusTest;
import org.junit.jupiter.api.Test;

/** Outside demo mode no response carries the demo marker. */
@QuarkusTest
class MemoryNotDemoModeTest {
    @Test
    void ordinaryResponsesAreNotMarkedAsDemo() {
        given().when().get("/memories/feed?lat=-6.890620&lng=107.610790")
                .then().statusCode(200)
                .header("X-Jezaku-Demo-Mode", nullValue());
    }
}
