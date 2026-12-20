package tech.kayys.jezaku.memory;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import jakarta.inject.Singleton;
import jakarta.ws.rs.WebApplicationException;
import org.eclipse.microprofile.config.inject.ConfigProperty;
import tech.kayys.jezaku.auth.ServiceTokenSource;

import java.io.IOException;
import java.net.URI;
import java.net.URLEncoder;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.Optional;

/**
 * Reads one media item from the media service's {@code GET /media/{mediaId}/reference}, so a memory created with a
 * real {@code mediaId} gets its URLs, owner, moderation state, content type and length from the media service.
 *
 * <p>Unconfigured (no {@code jezaku.memory.media-base-url}) it knows nothing, exactly as before. Configured, an
 * unknown media id (404) is "not found" and any other failure is a 503: a memory is never created on a guess.
 */
@Singleton
class HttpMemoryMedia implements RemoteMemoryMedia {
    private final HttpClient http = HttpClient.newHttpClient();
    private final ObjectMapper json = new ObjectMapper();
    private final Optional<String> mediaBaseUrl;
    private final Duration timeout;

    HttpMemoryMedia(
            @ConfigProperty(name = "jezaku.memory.media-base-url") Optional<String> mediaBaseUrl,
            @ConfigProperty(name = "jezaku.memory.request-timeout-seconds", defaultValue = "3") int timeoutSeconds) {
        this.mediaBaseUrl = mediaBaseUrl;
        this.timeout = Duration.ofSeconds(Math.max(1, timeoutSeconds));
    }

    boolean configured() {
        return mediaBaseUrl.map(String::trim).filter(value -> !value.isEmpty()).isPresent();
    }

    URI referenceUri(String mediaId) {
        String base = mediaBaseUrl.map(String::trim).filter(value -> !value.isEmpty())
                .orElseThrow(() -> new IllegalStateException("jezaku.memory.media-base-url is not configured"));
        String normalized = base.endsWith("/") ? base.substring(0, base.length() - 1) : base;
        String encoded = URLEncoder.encode(mediaId, StandardCharsets.UTF_8).replace("+", "%20");
        return URI.create(normalized + "/media/" + encoded + "/reference");
    }

    @Override
    public MemoryMediaReference lookup(String mediaId) {
        if (!configured() || mediaId == null || mediaId.isBlank()) {
            return null;
        }
        try {
            HttpResponse<String> response = http.send(
                    ServiceTokenSource.request(referenceUri(mediaId))
                            .timeout(timeout)
                            .GET()
                            .build(),
                    HttpResponse.BodyHandlers.ofString());
            if (response.statusCode() == 404) {
                return null;
            }
            if (response.statusCode() < 200 || response.statusCode() >= 300) {
                throw unavailable("Media lookup failed with status " + response.statusCode(), null);
            }
            MemoryMediaReference reference = fromJson(response.body());
            if (reference == null) {
                throw unavailable("Media service returned an incomplete reference", null);
            }
            return reference;
        } catch (WebApplicationException exception) {
            throw exception;
        } catch (IOException exception) {
            throw unavailable("Media lookup failed", exception);
        } catch (InterruptedException exception) {
            Thread.currentThread().interrupt();
            throw unavailable("Media lookup was interrupted", exception);
        } catch (RuntimeException exception) {
            throw unavailable("Media lookup is unavailable", exception);
        }
    }

    /** Null when the answer lacks something a memory cannot be created without. */
    MemoryMediaReference fromJson(String body) throws IOException {
        JsonNode node = json.readTree(body);
        String mediaId = text(node, "mediaId");
        String ownerId = text(node, "ownerId");
        String mediaUrl = text(node, "mediaUrl");
        String status = text(node, "status");
        String moderationStatus = text(node, "moderationStatus");
        String purpose = text(node, "purpose");
        if (mediaId == null || ownerId == null || mediaUrl == null || status == null
                || moderationStatus == null || purpose == null) {
            return null;
        }
        String thumbnailUrl = text(node, "thumbnailUrl");
        JsonNode duration = node.path("durationMillis");
        Long durationMillis = duration.isIntegralNumber() && duration.asLong() > 0 ? duration.asLong() : null;
        return new MemoryMediaReference(
                mediaId,
                ownerId,
                mediaUrl,
                thumbnailUrl == null ? mediaUrl : thumbnailUrl,
                status,
                moderationStatus,
                purpose,
                text(node, "contentType"),
                durationMillis);
    }

    private static String text(JsonNode node, String field) {
        JsonNode value = node.path(field);
        if (!value.isTextual()) {
            return null;
        }
        String trimmed = value.asText().trim();
        return trimmed.isEmpty() ? null : trimmed;
    }

    private static WebApplicationException unavailable(String message, Throwable cause) {
        return cause == null
                ? new WebApplicationException(message, 503)
                : new WebApplicationException(message, cause, 503);
    }
}
