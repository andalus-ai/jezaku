package tech.kayys.jezaku.extensions.validation;

import java.security.KeyFactory;
import java.security.Signature;
import java.security.spec.X509EncodedKeySpec;
import java.time.Clock;
import java.time.Instant;
import java.util.Base64;
import java.util.Optional;

/** Fail-closed Ed25519 verification for publisher-signed release metadata. */
public final class PublisherSignatureVerifier {
    private final PublisherSigningKeyResolver keys;
    private final Clock clock;

    public PublisherSignatureVerifier(PublisherSigningKeyResolver keys, Clock clock) {
        this.keys = keys;
        this.clock = clock;
    }

    public enum Status {
        VERIFIED, KEY_NOT_FOUND, PUBLISHER_MISMATCH, KEY_NOT_YET_VALID,
        KEY_EXPIRED, KEY_REVOKED, INVALID_SIGNATURE, INVALID_KEY, VERIFICATION_ERROR
    }

    public record VerificationResult(Status status) {
        public boolean verified() { return status == Status.VERIFIED; }
    }

    public VerificationResult verify(
            SignedReleaseMetadata metadata, String keyId, String signatureBase64) {
        if (metadata == null || keyId == null || keyId.isBlank()
                || signatureBase64 == null || signatureBase64.isBlank()) {
            return new VerificationResult(Status.INVALID_SIGNATURE);
        }
        Optional<PublisherSigningKey> found = keys.find(metadata.publisherId(), keyId);
        if (found.isEmpty()) return new VerificationResult(Status.KEY_NOT_FOUND);
        PublisherSigningKey key = found.get();
        if (!metadata.publisherId().equals(key.publisherId())) {
            return new VerificationResult(Status.PUBLISHER_MISMATCH);
        }

        Instant now = clock.instant();
        if (key.revokedAt() != null && !now.isBefore(key.revokedAt())) {
            return new VerificationResult(Status.KEY_REVOKED);
        }
        if (now.isBefore(key.notBefore())) return new VerificationResult(Status.KEY_NOT_YET_VALID);
        if (!now.isBefore(key.notAfter())) return new VerificationResult(Status.KEY_EXPIRED);

        final byte[] signatureBytes;
        try {
            signatureBytes = Base64.getDecoder().decode(signatureBase64);
        } catch (IllegalArgumentException malformedSignature) {
            return new VerificationResult(Status.INVALID_SIGNATURE);
        }
        if (signatureBytes.length != 64) return new VerificationResult(Status.INVALID_SIGNATURE);

        try {
            byte[] encodedKey = Base64.getDecoder().decode(key.publicKeyX509Base64());
            var publicKey = KeyFactory.getInstance("Ed25519")
                    .generatePublic(new X509EncodedKeySpec(encodedKey));
            Signature verifier = Signature.getInstance("Ed25519");
            verifier.initVerify(publicKey);
            verifier.update(metadata.canonicalBytes(keyId));
            return new VerificationResult(verifier.verify(signatureBytes)
                    ? Status.VERIFIED : Status.INVALID_SIGNATURE);
        } catch (IllegalArgumentException | java.security.GeneralSecurityException exception) {
            return new VerificationResult(Status.INVALID_KEY);
        } catch (RuntimeException exception) {
            return new VerificationResult(Status.VERIFICATION_ERROR);
        }
    }
}
