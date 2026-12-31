package tech.kayys.jezaku.camera;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.Signature;
import java.security.spec.X509EncodedKeySpec;
import java.security.KeyFactory;
import java.util.Base64;
import java.util.Map;
import java.util.stream.Collectors;

/** Fail-closed Ed25519 trust store loaded from operator-managed configuration. */
public final class CalibrationSignatureVerifier {
    private final Map<String, byte[]> publisherKeys;
    private final Map<String, byte[]> reviewerKeys;

    public CalibrationSignatureVerifier(String publisherConfig, String reviewerConfig) {
        publisherKeys = parse(publisherConfig);
        reviewerKeys = parse(reviewerConfig);
    }

    public boolean hasIndependentPublisherAndReviewerKeys(String publisherKeyId, String reviewerKeyId) {
        byte[] publisher = publisherKeys.get(publisherKeyId);
        byte[] reviewer = reviewerKeys.get(reviewerKeyId);
        return publisher != null && reviewer != null && !MessageDigest.isEqual(publisher, reviewer);
    }

    public boolean verifyPublisher(String keyId, byte[] digest, String signature) {
        return verify(publisherKeys, keyId, digest, signature);
    }

    public boolean verifyReviewer(String keyId, String attestation, String signature) {
        return verify(reviewerKeys, keyId,
                attestation.getBytes(StandardCharsets.UTF_8), signature);
    }

    public static String reviewAttestation(
            String profileId, int version, String platformId, String deviceModelId,
            String cameraId, String lensId, String sensorFrameId, String cameraFrameId,
            String imageGeometryFingerprint, String calibratedAt, String validUntil,
            String digest, String validationSessionId, String reviewerId, String reviewedAt) {
        return String.join("|", "JEZAKU-CALIBRATION-REVIEW-V1", profileId,
                Integer.toString(version), platformId, deviceModelId, cameraId, lensId,
                sensorFrameId, cameraFrameId, imageGeometryFingerprint, calibratedAt,
                validUntil, digest.toLowerCase(), validationSessionId, reviewerId,
                reviewedAt, "APPROVED");
    }

    /** True when an Instant can be represented exactly by Dart DateTime. */
    public static boolean isMicrosecondAligned(java.time.Instant value) {
        return value != null && value.getNano() % 1_000 == 0;
    }

    public static byte[] sha256(String payload) {
        try {
            return MessageDigest.getInstance("SHA-256")
                    .digest(payload.getBytes(StandardCharsets.UTF_8));
        } catch (Exception exception) {
            throw new IllegalStateException("SHA-256 is unavailable", exception);
        }
    }

    public static String hex(byte[] value) {
        return java.util.HexFormat.of().formatHex(value);
    }

    private static boolean verify(Map<String, byte[]> keys, String keyId,
            byte[] message, String encodedSignature) {
        if (keyId == null || encodedSignature == null) return false;
        byte[] key = keys.get(keyId);
        if (key == null) return false;
        try {
            var publicKey = KeyFactory.getInstance("Ed25519")
                    .generatePublic(new X509EncodedKeySpec(key));
            Signature verifier = Signature.getInstance("Ed25519");
            verifier.initVerify(publicKey);
            verifier.update(message);
            return verifier.verify(Base64.getDecoder().decode(encodedSignature));
        } catch (Exception exception) {
            return false;
        }
    }

    private static Map<String, byte[]> parse(String config) {
        if (config == null || config.isBlank()) return Map.of();
        try {
            return java.util.Arrays.stream(config.split(";"))
                    .map(String::trim).filter(item -> !item.isEmpty())
                    .map(item -> item.split("=", 2))
                    .filter(pair -> pair.length == 2 && !pair[0].isBlank())
                    .collect(Collectors.toUnmodifiableMap(
                            pair -> pair[0].trim(),
                            pair -> Base64.getDecoder().decode(pair[1].trim())));
        } catch (RuntimeException exception) {
            throw new IllegalArgumentException("Trusted calibration key configuration is malformed", exception);
        }
    }
}
