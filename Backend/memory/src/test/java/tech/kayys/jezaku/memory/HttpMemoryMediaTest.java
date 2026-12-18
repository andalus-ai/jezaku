package tech.kayys.jezaku.memory;

import com.sun.net.httpserver.HttpServer;
import jakarta.ws.rs.WebApplicationException;
import org.junit.jupiter.api.Test;

import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.util.Optional;
import java.util.concurrent.atomic.AtomicReference;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

class HttpMemoryMediaTest {
    private static final String VIDEO = """
            {"mediaId":"media_1","ownerId":"u1","mediaUrl":"https://cdn/v.mp4","thumbnailUrl":"https://cdn/p.jpg",
             "status":"active","moderationStatus":"approved","purpose":"anchor_media","contentType":"video/mp4",
             "memoryAttachable":true,"publicMemoryEligible":true,"updatedAt":"2026-12-18T00:00:00Z",
             "durationMillis":12000,"posterMediaId":"media_p"}""";

    private static HttpMemoryMedia unconfigured() {
        return new HttpMemoryMedia(Optional.empty(), 3);
    }

    private static HttpMemoryMedia at(String base) {
        return new HttpMemoryMedia(Optional.of(base), 3);
    }

    @Test
    void readsARecordingFromTheReferenceResponse() throws Exception {
        MemoryMediaReference reference = unconfigured().fromJson(VIDEO);

        assertEquals("media_1", reference.mediaId());
        assertEquals("u1", reference.ownerId());
        assertEquals("https://cdn/v.mp4", reference.mediaUrl());
        assertEquals("https://cdn/p.jpg", reference.thumbnailUrl());
        assertEquals("active", reference.status());
        assertEquals("approved", reference.moderationStatus());
        assertEquals("anchor_media", reference.purpose());
        assertEquals("video/mp4", reference.contentType());
        assertEquals(12_000L, reference.durationMillis());
    }

    @Test
    void aPhotoHasNoLengthAndAMissingCoverFallsBackToTheFile() throws Exception {
        MemoryMediaReference reference = unconfigured().fromJson("""
                {"mediaId":"m","ownerId":"u1","mediaUrl":"https://cdn/p.jpg","status":"active",
                 "moderationStatus":"pending","purpose":"memory_photo","contentType":"image/jpeg",
                 "durationMillis":null}""");

        assertEquals("https://cdn/p.jpg", reference.thumbnailUrl());
        assertNull(reference.durationMillis());
        assertEquals("image/jpeg", reference.contentType());
    }

    @Test
    void anUnknownOrJunkLengthIsDroppedNotGuessed() throws Exception {
        for (String duration : new String[] {"0", "-5", "\"long\"", "1.5"}) {
            MemoryMediaReference reference = unconfigured().fromJson(
                    VIDEO.replace("\"durationMillis\":12000", "\"durationMillis\":" + duration));

            assertNull(reference.durationMillis(), duration);
        }
    }

    @Test
    void anAnswerMissingWhatAMemoryNeedsIsNotAReference() throws Exception {
        for (String field : new String[] {"mediaId", "ownerId", "mediaUrl", "status", "moderationStatus", "purpose"}) {
            String broken = VIDEO.replace("\"" + field + "\"", "\"x_" + field + "\"");

            assertNull(unconfigured().fromJson(broken), field);
        }
        assertNull(unconfigured().fromJson("{}"));
    }

    @Test
    void buildsTheReferenceAddress() {
        assertEquals("http://media:8108/media/media_1/reference", at("http://media:8108/").referenceUri("media_1").toString());
        assertEquals("http://media:8108/media/a%20b%2Fc/reference", at("http://media:8108").referenceUri("a b/c").toString());
    }

    @Test
    void knowsNothingWhenNoMediaServiceIsConfigured() {
        assertFalse(unconfigured().configured());
        assertFalse(new HttpMemoryMedia(Optional.of("  "), 3).configured());
        assertNull(unconfigured().lookup("media_1"));
        assertTrue(at("http://media:8108").configured());
    }

    @Test
    void asksTheMediaServiceForTheReference() throws Exception {
        AtomicReference<String> path = new AtomicReference<>();
        HttpServer server = server(200, VIDEO, path);
        try {
            server.start();

            MemoryMediaReference reference = at(base(server)).lookup("media_1");

            assertEquals("/media/media_1/reference", path.get());
            assertEquals("video/mp4", reference.contentType());
        } finally {
            server.stop(0);
        }
    }

    @Test
    void anUnknownMediaIdIsNotFoundNotAnError() throws Exception {
        HttpServer server = server(404, "{}", new AtomicReference<>());
        try {
            server.start();

            assertNull(at(base(server)).lookup("missing"));
        } finally {
            server.stop(0);
        }
    }

    @Test
    void aBrokenMediaServiceIsUnavailableNeverAGuess() throws Exception {
        for (int status : new int[] {500, 503, 401}) {
            HttpServer server = server(status, "{}", new AtomicReference<>());
            try {
                server.start();

                WebApplicationException failure = assertThrows(
                        WebApplicationException.class, () -> at(base(server)).lookup("media_1"));

                assertEquals(503, failure.getResponse().getStatus(), "status " + status);
            } finally {
                server.stop(0);
            }
        }
    }

    @Test
    void anIncompleteAnswerIsUnavailable() throws Exception {
        HttpServer server = server(200, "{\"mediaId\":\"media_1\"}", new AtomicReference<>());
        try {
            server.start();

            WebApplicationException failure = assertThrows(
                    WebApplicationException.class, () -> at(base(server)).lookup("media_1"));

            assertEquals(503, failure.getResponse().getStatus());
        } finally {
            server.stop(0);
        }
    }

    @Test
    void anUnreachableMediaServiceIsUnavailable() {
        WebApplicationException failure = assertThrows(
                WebApplicationException.class, () -> at("http://127.0.0.1:1").lookup("media_1"));

        assertEquals(503, failure.getResponse().getStatus());
    }

    private static String base(HttpServer server) {
        return "http://127.0.0.1:" + server.getAddress().getPort();
    }

    private static HttpServer server(int status, String body, AtomicReference<String> path) throws Exception {
        HttpServer server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        server.createContext("/", exchange -> {
            path.set(exchange.getRequestURI().getRawPath());
            byte[] bytes = body.getBytes(StandardCharsets.UTF_8);
            exchange.getResponseHeaders().add("content-type", "application/json");
            exchange.sendResponseHeaders(status, bytes.length);
            exchange.getResponseBody().write(bytes);
            exchange.close();
        });
        return server;
    }
}
