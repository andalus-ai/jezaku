package tech.kayys.jezaku.camera;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;

import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.Base64;
import java.util.HexFormat;

import static org.junit.jupiter.api.Assertions.*;

class CalibrationS25InteropFixtureTest {
    @Test
    void verifiesTheSharedPublisherAndReviewerGoldenFixture() throws Exception {
        try (InputStream input = getClass().getResourceAsStream(
                "/calibration-s25-ed25519-interoperability-v1.json")) {
            assertNotNull(input);
            JsonNode fixture = new ObjectMapper().readTree(input);
            String payload = fixture.get("profilePayload").asText();
            byte[] digest = CalibrationSignatureVerifier.sha256(payload);
            assertEquals(fixture.get("evidenceDigestSha256Hex").asText(),
                    CalibrationSignatureVerifier.hex(digest));

            String publisherKeyId = fixture.get("publisherKeyId").asText();
            String reviewerKeyId = fixture.get("reviewerKeyId").asText();
            CalibrationSignatureVerifier verifier = new CalibrationSignatureVerifier(
                    publisherKeyId + "=" + fixture.get("publisherPublicKeySpkiBase64").asText(),
                    reviewerKeyId + "=" + fixture.get("reviewerPublicKeySpkiBase64").asText());

            assertTrue(verifier.verifyPublisher(publisherKeyId, digest,
                    fixture.get("publisherSignatureBase64").asText()));

            JsonNode timestamps = fixture.get("timestamps");
            for (String field : new String[]{"calibratedAt", "validUntil", "reviewedAt"}) {
                String canonical = timestamps.get(field).asText();
                assertEquals(canonical, Instant.parse(canonical).toString());
            }
            String attestation = CalibrationSignatureVerifier.reviewAttestation(
                    "rear-wide-v1", 7, "android", "device-model-x", "0", "wide",
                    "android.sensor-event.device", "android.camera.back.wide",
                    "geom-sha256-v1", timestamps.get("calibratedAt").asText(),
                    timestamps.get("validUntil").asText(),
                    fixture.get("evidenceDigestSha256Hex").asText(),
                    "validation-session-7", "reviewer-ops-7",
                    timestamps.get("reviewedAt").asText());
            assertEquals(fixture.get("reviewerAttestationPayload").asText(), attestation);
            assertTrue(verifier.verifyReviewer(reviewerKeyId, attestation,
                    fixture.get("reviewerSignatureBase64").asText()));
            assertFalse(verifier.verifyReviewer(reviewerKeyId, attestation + "|tampered",
                    fixture.get("reviewerSignatureBase64").asText()));
        }
    }

    @Test
    void acceptsOnlyTimestampPrecisionDartCanRepresentExactly() {
        assertTrue(CalibrationSignatureVerifier.isMicrosecondAligned(
                Instant.parse("2026-12-01T00:00:00Z")));
        assertTrue(CalibrationSignatureVerifier.isMicrosecondAligned(
                Instant.parse("2027-06-01T00:00:00.123Z")));
        assertTrue(CalibrationSignatureVerifier.isMicrosecondAligned(
                Instant.parse("2026-12-01T00:05:00.123456Z")));
        assertTrue(CalibrationSignatureVerifier.isMicrosecondAligned(
                Instant.parse("2026-12-01T00:05:00.123456000Z")));
        assertFalse(CalibrationSignatureVerifier.isMicrosecondAligned(
                Instant.parse("2026-12-01T00:05:00.123456789Z")));
    }
}
