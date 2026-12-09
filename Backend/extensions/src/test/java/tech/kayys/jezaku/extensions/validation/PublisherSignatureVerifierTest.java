package tech.kayys.jezaku.extensions.validation;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import java.security.KeyPair;
import java.security.KeyPairGenerator;
import java.security.Signature;
import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.Base64;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.*;

class PublisherSignatureVerifierTest {
    private static final Instant NOW = Instant.parse("2026-11-29T08:00:00Z");
    private KeyPair pair;
    private SignedReleaseMetadata metadata;
    private PublisherSigningKey key;
    private PublisherSignatureVerifier verifier;

    @BeforeEach
    void setUp() throws Exception {
        var generator = KeyPairGenerator.getInstance("Ed25519");
        pair = generator.generateKeyPair();
        metadata = metadata("a".repeat(64));
        key = key(NOW.minusSeconds(60), NOW.plusSeconds(3600), null);
        verifier = new PublisherSignatureVerifier((publisher, keyId) ->
                "publisher.demo".equals(publisher) && "key-2026-01".equals(keyId)
                        ? Optional.of(key) : Optional.empty(),
                Clock.fixed(NOW, ZoneOffset.UTC));
    }

    @Test
    void verifiesPublisherSignatureForExactReleaseIdentity() throws Exception {
        var result = verifier.verify(metadata, key.keyId(), sign(metadata, key.keyId()));
        assertTrue(result.verified());
        assertEquals(PublisherSignatureVerifier.Status.VERIFIED, result.status());
    }

    @Test
    void rejectsArtifactDigestSubstitution() throws Exception {
        var signature = sign(metadata, key.keyId());
        var substituted = metadata("b".repeat(64));
        assertEquals(PublisherSignatureVerifier.Status.INVALID_SIGNATURE,
                verifier.verify(substituted, key.keyId(), signature).status());
    }

    @Test
    void bindsKeyIdIntoSignedPayload() throws Exception {
        var signature = sign(metadata, key.keyId());
        assertEquals(PublisherSignatureVerifier.Status.KEY_NOT_FOUND,
                verifier.verify(metadata, "key-2026-02", signature).status());
    }

    @Test
    void rejectsUnknownKey() {
        assertEquals(PublisherSignatureVerifier.Status.KEY_NOT_FOUND,
                verifier.verify(metadata, "unknown", "AA==").status());
    }

    @Test
    void rejectsRevokedKey() throws Exception {
        key = key(NOW.minusSeconds(3600), NOW.plusSeconds(3600), NOW.minusSeconds(1));
        assertEquals(PublisherSignatureVerifier.Status.KEY_REVOKED,
                verifier.verify(metadata, key.keyId(), sign(metadata, key.keyId())).status());
    }

    @Test
    void rejectsExpiredKey() throws Exception {
        key = key(NOW.minusSeconds(3600), NOW, null);
        assertEquals(PublisherSignatureVerifier.Status.KEY_EXPIRED,
                verifier.verify(metadata, key.keyId(), sign(metadata, key.keyId())).status());
    }

    @Test
    void rejectsKeyThatIsNotYetValid() throws Exception {
        key = key(NOW.plusSeconds(1), NOW.plusSeconds(3600), null);
        assertEquals(PublisherSignatureVerifier.Status.KEY_NOT_YET_VALID,
                verifier.verify(metadata, key.keyId(), sign(metadata, key.keyId())).status());
    }

    @Test
    void rejectsMalformedSignature() {
        assertEquals(PublisherSignatureVerifier.Status.INVALID_SIGNATURE,
                verifier.verify(metadata, key.keyId(), "not-base64!").status());
    }

    @Test
    void rejectsUnsupportedSigningAlgorithmAtKeyRegistration() {
        assertThrows(IllegalArgumentException.class, () -> new PublisherSigningKey(
                "publisher.demo", "key-2026-01", "RS256",
                Base64.getEncoder().encodeToString(pair.getPublic().getEncoded()),
                NOW.minusSeconds(1), NOW.plusSeconds(1), null));
    }

    private PublisherSigningKey key(Instant from, Instant until, Instant revokedAt) {
        return new PublisherSigningKey(
                "publisher.demo", "key-2026-01", "Ed25519",
                Base64.getEncoder().encodeToString(pair.getPublic().getEncoded()),
                from, until, revokedAt);
    }

    private SignedReleaseMetadata metadata(String artifactDigest) {
        return new SignedReleaseMetadata("publisher.demo", "demo.weather", "1.2.3",
                "c".repeat(64), artifactDigest);
    }

    private String sign(SignedReleaseMetadata value, String keyId) throws Exception {
        Signature signer = Signature.getInstance("Ed25519");
        signer.initSign(pair.getPrivate());
        signer.update(value.canonicalBytes(keyId));
        return Base64.getEncoder().encodeToString(signer.sign());
    }
}
