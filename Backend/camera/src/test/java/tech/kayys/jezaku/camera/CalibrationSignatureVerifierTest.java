package tech.kayys.jezaku.camera;

import org.junit.jupiter.api.Test;

import java.security.KeyPair;
import java.security.KeyPairGenerator;
import java.security.Signature;
import java.util.Base64;

import static org.junit.jupiter.api.Assertions.*;

class CalibrationSignatureVerifierTest {
    @Test
    void acceptsOnlySignaturesFromConfiguredPublisherAndReviewerKeys() throws Exception {
        KeyPair publisher = keyPair();
        KeyPair reviewer = keyPair();
        String publisherConfig = "publisher-1=" + Base64.getEncoder().encodeToString(
                publisher.getPublic().getEncoded());
        String reviewerConfig = "reviewer-1=" + Base64.getEncoder().encodeToString(
                reviewer.getPublic().getEncoded());
        CalibrationSignatureVerifier verifier =
                new CalibrationSignatureVerifier(publisherConfig, reviewerConfig);

        byte[] digest = CalibrationSignatureVerifier.sha256("{\"fx\":900}");
        String publisherSignature = sign(publisher, digest);
        String attestation = CalibrationSignatureVerifier.reviewAttestation(
                "rear-wide", 3, "android", "model-a", "0", "wide", "sensor-a",
                "camera-a", "crop-0", "2026-12-01T00:00:00Z", "2027-01-01T00:00:00Z",
                "a".repeat(64), "session-1", "reviewer-user-1", "2026-12-29T10:00:00Z");
        String reviewSignature = sign(reviewer,
                attestation.getBytes(java.nio.charset.StandardCharsets.UTF_8));

        assertTrue(verifier.verifyPublisher("publisher-1", digest, publisherSignature));
        assertTrue(verifier.verifyReviewer("reviewer-1", attestation, reviewSignature));
        assertFalse(verifier.verifyPublisher("unknown", digest, publisherSignature));
        assertFalse(verifier.verifyReviewer("reviewer-1", attestation + "|tampered", reviewSignature));
        assertFalse(verifier.verifyPublisher("publisher-1", new byte[]{1, 2, 3}, publisherSignature));
        assertTrue(verifier.hasIndependentPublisherAndReviewerKeys("publisher-1", "reviewer-1"));
        assertFalse(verifier.hasIndependentPublisherAndReviewerKeys("publisher-1", "publisher-1"));
    }

    @Test
    void duplicatePublicKeyUnderDifferentIdsIsNotIndependent() throws Exception {
        KeyPair shared = keyPair();
        String encoded = Base64.getEncoder().encodeToString(shared.getPublic().getEncoded());
        CalibrationSignatureVerifier verifier = new CalibrationSignatureVerifier(
                "publisher=" + encoded, "reviewer-alias=" + encoded);
        assertFalse(verifier.hasIndependentPublisherAndReviewerKeys("publisher", "reviewer-alias"));
    }

    @Test
    void emptyTrustStoreRejectsAllSignatures() {
        CalibrationSignatureVerifier verifier = new CalibrationSignatureVerifier("", "");
        assertFalse(verifier.verifyPublisher("publisher", new byte[]{1}, "AA=="));
        assertFalse(verifier.verifyReviewer("reviewer", "approved", "AA=="));
    }

    @Test
    void reviewApprovalBindsExactDeviceAndImageIdentity() {
        String first = CalibrationSignatureVerifier.reviewAttestation(
                "p", 1, "android", "model-a", "0", "wide", "sensor-a",
                "camera-a", "crop-0", "2026-12-01T00:00:00Z",
                "2027-01-01T00:00:00Z", "a".repeat(64), "session",
                "reviewer", "2026-12-02T00:00:00Z");
        String changedCamera = CalibrationSignatureVerifier.reviewAttestation(
                "p", 1, "android", "model-a", "1", "wide", "sensor-a",
                "camera-a", "crop-0", "2026-12-01T00:00:00Z",
                "2027-01-01T00:00:00Z", "a".repeat(64), "session",
                "reviewer", "2026-12-02T00:00:00Z");
        assertNotEquals(first, changedCamera);
    }

    private static KeyPair keyPair() throws Exception {
        return KeyPairGenerator.getInstance("Ed25519").generateKeyPair();
    }

    private static String sign(KeyPair pair, byte[] message) throws Exception {
        Signature signature = Signature.getInstance("Ed25519");
        signature.initSign(pair.getPrivate());
        signature.update(message);
        return Base64.getEncoder().encodeToString(signature.sign());
    }
}
