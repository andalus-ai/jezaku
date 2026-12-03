package tech.kayys.jezaku.identity.admin;

import org.junit.jupiter.api.Test;

import java.time.Instant;
import java.util.List;

import static org.junit.jupiter.api.Assertions.*;

class AdminAccessPolicyTest {
    private static final Instant NOW = Instant.parse("2026-12-03T04:00:00Z");
    private static final AdminAccessPolicy.ResourceScope PLATFORM =
            new AdminAccessPolicy.ResourceScope(AdminAccessPolicy.ScopeType.PLATFORM, null);
    private static final AdminAccessPolicy.ResourceScope TENANT_A =
            new AdminAccessPolicy.ResourceScope(AdminAccessPolicy.ScopeType.TENANT, "tenant-a");
    private static final AdminAccessPolicy.ResourceScope TENANT_B =
            new AdminAccessPolicy.ResourceScope(AdminAccessPolicy.ScopeType.TENANT, "tenant-b");

    private AdminAccessPolicy.AdminGrant grant(
            String subject, String permission, AdminAccessPolicy.ResourceScope scope,
            AdminAccessPolicy.GrantStatus status, Instant from, Instant until) {
        return new AdminAccessPolicy.AdminGrant(subject, permission, scope, status, from, until);
    }

    @Test
    void exactTenantGrantAllowsOnlyItsTenant() {
        var grants = List.of(grant("operator-1", "admin.moderation.review", TENANT_A,
                AdminAccessPolicy.GrantStatus.ACTIVE, NOW.minusSeconds(60), null));

        assertTrue(AdminAccessPolicy.evaluate("operator-1", "admin.moderation.review", TENANT_A, grants, NOW).allowed());
        assertEquals(AdminAccessPolicy.DenialReason.NO_MATCHING_GRANT,
                AdminAccessPolicy.evaluate("operator-1", "admin.moderation.review", TENANT_B, grants, NOW).reason());
    }

    @Test
    void platformGrantCoversNarrowerScope() {
        var grants = List.of(grant("operator-1", "admin.audit.read", PLATFORM,
                AdminAccessPolicy.GrantStatus.ACTIVE, NOW.minusSeconds(60), null));

        assertTrue(AdminAccessPolicy.evaluate("operator-1", "admin.audit.read", TENANT_A, grants, NOW).allowed());
    }

    @Test
    void suspendedRevokedAndExpiredGrantsDeny() {
        var suspended = grant("operator-1", "admin.moderation.review", TENANT_A,
                AdminAccessPolicy.GrantStatus.SUSPENDED, NOW.minusSeconds(60), null);
        var revoked = grant("operator-1", "admin.moderation.review", TENANT_A,
                AdminAccessPolicy.GrantStatus.REVOKED, NOW.minusSeconds(60), null);
        var expired = grant("operator-1", "admin.moderation.review", TENANT_A,
                AdminAccessPolicy.GrantStatus.ACTIVE, NOW.minusSeconds(120), NOW.minusSeconds(1));

        for (var grant : List.of(suspended, revoked, expired)) {
            assertFalse(AdminAccessPolicy.evaluate("operator-1", "admin.moderation.review",
                    TENANT_A, List.of(grant), NOW).allowed());
        }
    }

    @Test
    void unknownPermissionAndUnsupportedScopeFailClosed() {
        assertEquals(AdminAccessPolicy.DenialReason.UNKNOWN_PERMISSION,
                AdminAccessPolicy.evaluate("operator-1", "admin.magic", TENANT_A, List.of(), NOW).reason());
        assertEquals(AdminAccessPolicy.DenialReason.UNSUPPORTED_SCOPE,
                AdminAccessPolicy.evaluate("operator-1", "admin.moderation.review", PLATFORM, List.of(), NOW).reason());
    }

    @Test
    void delegationRequiresBothAssignmentAndPermissionAuthorityAndForbidsSelfGrant() {
        var grants = List.of(
                grant("operator-1", "admin.roles.assign", PLATFORM,
                        AdminAccessPolicy.GrantStatus.ACTIVE, NOW.minusSeconds(60), null),
                grant("operator-1", "admin.moderation.review", TENANT_A,
                        AdminAccessPolicy.GrantStatus.ACTIVE, NOW.minusSeconds(60), null));

        assertTrue(AdminAccessPolicy.canDelegate("operator-1", "operator-2",
                "admin.moderation.review", TENANT_A, grants, NOW).allowed());
        assertFalse(AdminAccessPolicy.canDelegate("operator-1", "operator-2",
                "admin.moderation.review", TENANT_B, grants, NOW).allowed());
        assertFalse(AdminAccessPolicy.canDelegate("operator-1", "operator-1",
                "admin.moderation.review", TENANT_A, grants, NOW).allowed());

        var jurisdiction = new AdminAccessPolicy.ResourceScope(
                AdminAccessPolicy.ScopeType.JURISDICTION, "jurisdiction-7");
        var jurisdictionGrants = List.of(
                grant("operator-1", "admin.roles.assign", PLATFORM,
                        AdminAccessPolicy.GrantStatus.ACTIVE, NOW.minusSeconds(60), null),
                grant("operator-1", "admin.safety.restrictions.propose", jurisdiction,
                        AdminAccessPolicy.GrantStatus.ACTIVE, NOW.minusSeconds(60), null));
        assertTrue(AdminAccessPolicy.canDelegate("operator-1", "operator-3",
                "admin.safety.restrictions.propose", jurisdiction, jurisdictionGrants, NOW).allowed());
    }

    @Test
    void highImpactPermissionsRequireIndependentApproval() {
        assertTrue(AdminAccessPolicy.requiresIndependentApproval("admin.roles.assign"));
        assertTrue(AdminAccessPolicy.requiresIndependentApproval("admin.configuration.propose"));
        assertFalse(AdminAccessPolicy.requiresIndependentApproval("admin.audit.read"));
    }
    @Test
    void futureDatedGrantDoesNotAuthorizeBeforeItsStart() {
        var future = grant("operator-1", "admin.moderation.review", TENANT_A,
                AdminAccessPolicy.GrantStatus.ACTIVE, NOW.plusSeconds(1), null);
        assertEquals(AdminAccessPolicy.DenialReason.NO_MATCHING_GRANT,
                AdminAccessPolicy.evaluate("operator-1", "admin.moderation.review",
                        TENANT_A, List.of(future), NOW).reason());
    }

    @Test
    void malformedScopeAndGrantExpiryAreRejectedAtConstruction() {
        assertThrows(IllegalArgumentException.class, () ->
                new AdminAccessPolicy.ResourceScope(AdminAccessPolicy.ScopeType.TENANT, " "));
        assertThrows(IllegalArgumentException.class, () ->
                new AdminAccessPolicy.AdminGrant("operator-1", "admin.audit.read", PLATFORM,
                        AdminAccessPolicy.GrantStatus.ACTIVE, NOW, NOW));
    }

}
