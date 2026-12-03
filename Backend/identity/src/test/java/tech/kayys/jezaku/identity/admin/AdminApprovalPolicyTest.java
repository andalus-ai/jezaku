package tech.kayys.jezaku.identity.admin;

import org.junit.jupiter.api.Test;

import java.time.Instant;
import java.util.List;

import static org.junit.jupiter.api.Assertions.*;

class AdminApprovalPolicyTest {
    private static final Instant NOW = Instant.parse("2026-12-03T04:00:00Z");
    private static final String DIGEST = "a".repeat(64);

    private AdminApprovalPolicy.ApprovalEvidence evidence(
            String requester, String approver, AdminApprovalPolicy.Status status,
            String requestedDigest, String approvedDigest, Instant expiry) {
        return new AdminApprovalPolicy.ApprovalEvidence(
                requester, approver, status, requestedDigest, approvedDigest, expiry);
    }

    @Test
    void permitsOnlyApprovedUnexpiredIndependentMatchingPayload() {
        var valid = evidence("requester", "approver", AdminApprovalPolicy.Status.APPROVED,
                DIGEST, DIGEST, NOW.plusSeconds(300));
        assertTrue(AdminApprovalPolicy.mayExecute(valid, NOW).allowed());
    }

    @Test
    void rejectsSelfApproval() {
        var self = evidence("operator", "operator", AdminApprovalPolicy.Status.APPROVED,
                DIGEST, DIGEST, NOW.plusSeconds(300));
        assertEquals(AdminApprovalPolicy.DenialReason.SAME_PRINCIPAL,
                AdminApprovalPolicy.mayExecute(self, NOW).reason());
    }

    @Test
    void rejectsPendingRejectedExpiredAndInvalidatedApprovals() {
        for (var status : List.of(AdminApprovalPolicy.Status.PENDING,
                AdminApprovalPolicy.Status.REJECTED, AdminApprovalPolicy.Status.EXPIRED,
                AdminApprovalPolicy.Status.INVALIDATED)) {
            var value = evidence("requester", "approver", status, DIGEST, DIGEST, NOW.plusSeconds(300));
            assertFalse(AdminApprovalPolicy.mayExecute(value, NOW).allowed());
        }
    }

    @Test
    void rejectsPayloadMutationAndExpiredApproval() {
        var changed = evidence("requester", "approver", AdminApprovalPolicy.Status.APPROVED,
                DIGEST, "b".repeat(64), NOW.plusSeconds(300));
        var expired = evidence("requester", "approver", AdminApprovalPolicy.Status.APPROVED,
                DIGEST, DIGEST, NOW);

        assertEquals(AdminApprovalPolicy.DenialReason.PAYLOAD_MISMATCH,
                AdminApprovalPolicy.mayExecute(changed, NOW).reason());
        assertEquals(AdminApprovalPolicy.DenialReason.EXPIRED,
                AdminApprovalPolicy.mayExecute(expired, NOW).reason());
    }

    @Test
    void requiresSha256Digests() {
        assertThrows(IllegalArgumentException.class, () ->
                evidence("requester", "approver", AdminApprovalPolicy.Status.APPROVED,
                        "not-a-digest", DIGEST, NOW.plusSeconds(300)));
    }
}
