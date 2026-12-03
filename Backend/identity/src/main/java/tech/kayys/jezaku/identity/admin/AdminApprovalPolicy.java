package tech.kayys.jezaku.identity.admin;

import java.time.Instant;
import java.util.Objects;

/** Validation rules for server-owned, immutable administrative approval evidence. */
public final class AdminApprovalPolicy {
    private AdminApprovalPolicy() {
    }

    public enum Status {
        PENDING,
        APPROVED,
        REJECTED,
        EXPIRED,
        INVALIDATED
    }

    public enum DenialReason {
        NONE,
        MISSING_PRINCIPAL,
        SAME_PRINCIPAL,
        NOT_APPROVED,
        EXPIRED,
        PAYLOAD_MISMATCH
    }

    public record ApprovalEvidence(
            String requesterId,
            String approverId,
            Status status,
            String requestedPayloadDigest,
            String approvedPayloadDigest,
            Instant expiresAt) {
        public ApprovalEvidence {
            requireText(requesterId, "requesterId");
            Objects.requireNonNull(status, "status is required");
            requireDigest(requestedPayloadDigest, "requestedPayloadDigest");
            if (approvedPayloadDigest != null) {
                requireDigest(approvedPayloadDigest, "approvedPayloadDigest");
            }
            Objects.requireNonNull(expiresAt, "expiresAt is required");
        }
    }

    public record Decision(boolean allowed, DenialReason reason) {
        public Decision {
            Objects.requireNonNull(reason, "reason is required");
            if (allowed != (reason == DenialReason.NONE)) {
                throw new IllegalArgumentException("decision outcome and reason are inconsistent");
            }
        }
    }

    public static Decision mayExecute(ApprovalEvidence evidence, Instant now) {
        if (evidence == null || now == null
                || evidence.approverId() == null || evidence.approverId().isBlank()) {
            return deny(DenialReason.MISSING_PRINCIPAL);
        }
        if (evidence.requesterId().equals(evidence.approverId())) {
            return deny(DenialReason.SAME_PRINCIPAL);
        }
        if (evidence.status() != Status.APPROVED) {
            return deny(DenialReason.NOT_APPROVED);
        }
        if (!evidence.expiresAt().isAfter(now)) {
            return deny(DenialReason.EXPIRED);
        }
        if (!evidence.requestedPayloadDigest().equals(evidence.approvedPayloadDigest())) {
            return deny(DenialReason.PAYLOAD_MISMATCH);
        }
        return new Decision(true, DenialReason.NONE);
    }

    private static Decision deny(DenialReason reason) {
        return new Decision(false, reason);
    }

    private static void requireText(String value, String name) {
        if (value == null || value.isBlank()) {
            throw new IllegalArgumentException(name + " is required");
        }
    }

    private static void requireDigest(String value, String name) {
        requireText(value, name);
        if (!value.matches("[a-fA-F0-9]{64}")) {
            throw new IllegalArgumentException(name + " must be a SHA-256 hex digest");
        }
    }
}
