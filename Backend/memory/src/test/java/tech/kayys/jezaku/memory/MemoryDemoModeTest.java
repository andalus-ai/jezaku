package tech.kayys.jezaku.memory;

import static io.restassured.RestAssured.given;
import static org.hamcrest.Matchers.equalTo;

import io.quarkus.test.junit.QuarkusTest;
import io.quarkus.test.junit.QuarkusTestProfile;
import io.quarkus.test.junit.TestProfile;
import org.junit.jupiter.api.Test;

import java.util.Map;

/** A service running in demo mode answers anonymous callers and says so in every response. */
@QuarkusTest
@TestProfile(MemoryDemoModeTest.Demo.class)
class MemoryDemoModeTest {
    public static class Demo implements QuarkusTestProfile {
        @Override
        public Map<String, String> getConfigOverrides() {
            return Map.of("jezaku.demo-mode", "true");
        }
    }

    @Test
    void anonymousCallersAreServedAndTheResponseIsMarkedAsDemo() {
        given().when().get("/memories/feed?lat=-6.890620&lng=107.610790")
                .then().statusCode(200)
                .header("X-Jezaku-Demo-Mode", equalTo("true"));
    }
}
