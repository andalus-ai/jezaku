package tech.kayys.jezaku.identity.admin;

import java.time.Instant;
import java.util.Collection;
import java.util.EnumSet;
import java.util.Map;
import java.util.Objects;
import java.util.Set;

/**
 * Pure, deny-by-default administrative authorization primitives.
 *
 * <p>This class deliberately has no persistence, HTTP or token integration. A caller must
 * provide grants loaded from a trusted durable store and a resource scope resolved by the
 * owning domain. Never construct either from browser-supplied role or scope claims.
 */
public final class AdminAccessPolicy {
    private AdminAccessPolicy() {
    }

    public enum ScopeType {
        PLATFORM,
        TENANT,
        JURISDICTION,
        RESOURCE
    }

    public enum GrantStatus {
        ACTIVE,
        SUSPENDED,
        REVOKED
    }

    public enum Outcome {
        ALLOW,
        DENY
    }

    public enum DenialReason {
        NONE,
        MISSING_SUBJECT,
        UNKNOWN_PERMISSION,
        UNSUPPORTED_SCOPE,
        NO_MATCHING_GRANT
    }

    public record ResourceScope(ScopeType type, String id) {
        public ResourceScope {
            Objects.requireNonNull(type, "scope type is required");
            if (type == ScopeType.PLATFORM) {
                if (id != null && !id.isBlank()) {
                    throw new IllegalArgumentException("platform scope must not have an id");
                }
                id = null;
            } else if (id == null || id.isBlank()) {
                throw new IllegalArgumentException("non-platform scope requires an id");
            } else {
                id = id.trim();
            }
        }

        public boolean covers(ResourceScope target) {
            Objects.requireNonNull(target, "target scope is required");
            return type == ScopeType.PLATFORM
                    || (type == target.type && Objects.equals(id, target.id));
        }
    }

    public record AdminGrant(
            String subjectId,
            String permission,
            ResourceScope scope,
            GrantStatus status,
            Instant validFrom,
            Instant expiresAt) {
        public AdminGrant {
            requireText(subjectId, "subjectId");
            requireText(permission, "permission");
            Objects.requireNonNull(scope, "grant scope is required");
            Objects.requireNonNull(status, "grant status is required");
            Objects.requireNonNull(validFrom, "validFrom is required");
            if (expiresAt != null && !expiresAt.isAfter(validFrom)) {
                throw new IllegalArgumentException("expiresAt must be after validFrom");
            }
        }

        public boolean activeAt(Instant now) {
            return status == GrantStatus.ACTIVE
                    && !validFrom.isAfter(now)
                    && (expiresAt == null || expiresAt.isAfter(now));
        }
    }

    public record Decision(Outcome outcome, DenialReason reason) {
        public Decision {
            Objects.requireNonNull(outcome, "outcome is required");
            Objects.requireNonNull(reason, "reason is required");
            if ((outcome == Outcome.ALLOW) != (reason == DenialReason.NONE)) {
                throw new IllegalArgumentException("decision outcome and reason are inconsistent");
            }
        }

        public boolean allowed() {
            return outcome == Outcome.ALLOW;
        }
    }

    private static final Map<String, Set<ScopeType>> PERMISSIONS = Map.ofEntries(
            Map.entry("admin.dashboard.read", EnumSet.of(ScopeType.PLATFORM)),
            Map.entry("admin.operators.read", EnumSet.of(ScopeType.PLATFORM)),
            Map.entry("admin.operators.manage", EnumSet.of(ScopeType.PLATFORM)),
            Map.entry("admin.roles.read", EnumSet.of(ScopeType.PLATFORM)),
            Map.entry("admin.roles.assign", EnumSet.of(ScopeType.PLATFORM, ScopeType.TENANT)),
            Map.entry("admin.audit.read", EnumSet.allOf(ScopeType.class)),
            Map.entry("admin.moderation.read", EnumSet.of(ScopeType.TENANT, ScopeType.RESOURCE)),
            Map.entry("admin.moderation.review", EnumSet.of(ScopeType.TENANT, ScopeType.RESOURCE)),
            Map.entry("admin.safety.restrictions.read", EnumSet.of(ScopeType.JURISDICTION)),
            Map.entry("admin.safety.restrictions.propose", EnumSet.of(ScopeType.JURISDICTION)),
            Map.entry("admin.safety.restrictions.approve", EnumSet.of(ScopeType.JURISDICTION)),
            Map.entry("admin.safety.emergency.activate", EnumSet.of(ScopeType.JURISDICTION)),
            Map.entry("admin.commerce.merchants.review", EnumSet.of(ScopeType.TENANT, ScopeType.RESOURCE)),
            Map.entry("admin.commerce.campaigns.manage", EnumSet.of(ScopeType.TENANT, ScopeType.RESOURCE)),
            Map.entry("admin.extensions.review", EnumSet.of(ScopeType.PLATFORM, ScopeType.RESOURCE)),
            Map.entry("admin.extensions.publish", EnumSet.of(ScopeType.PLATFORM, ScopeType.RESOURCE)),
            Map.entry("admin.extensions.revoke", EnumSet.of(ScopeType.PLATFORM, ScopeType.RESOURCE)),
            Map.entry("admin.operations.read", EnumSet.of(ScopeType.PLATFORM)),
            Map.entry("admin.operations.jobs.retry", EnumSet.of(ScopeType.PLATFORM, ScopeType.RESOURCE)),
            Map.entry("admin.configuration.read", EnumSet.of(ScopeType.PLATFORM)),
            Map.entry("admin.configuration.propose", EnumSet.of(ScopeType.PLATFORM)),
            Map.entry("admin.configuration.approve", EnumSet.of(ScopeType.PLATFORM))
    );

    private static final Set<String> INDEPENDENT_APPROVAL_PERMISSIONS = Set.of(
            "admin.operators.manage",
            "admin.roles.assign",
            "admin.safety.restrictions.approve",
            "admin.safety.emergency.activate",
            "admin.extensions.publish",
            "admin.extensions.revoke",
            "admin.operations.jobs.retry",
            "admin.configuration.propose",
            "admin.configuration.approve"
    );

    public static Set<String> permissionKeys() {
        return PERMISSIONS.keySet();
    }

    public static boolean requiresIndependentApproval(String permission) {
        return permission != null && INDEPENDENT_APPROVAL_PERMISSIONS.contains(permission);
    }

    public static Decision evaluate(
            String subjectId,
            String permission,
            ResourceScope target,
            Collection<AdminGrant> grants,
            Instant now) {
        if (subjectId == null || subjectId.isBlank()) {
            return deny(DenialReason.MISSING_SUBJECT);
        }
        if (permission == null || !PERMISSIONS.containsKey(permission)) {
            return deny(DenialReason.UNKNOWN_PERMISSION);
        }
        if (target == null || now == null
                || !PERMISSIONS.get(permission).contains(target.type())) {
            return deny(DenialReason.UNSUPPORTED_SCOPE);
        }
        if (grants == null || grants.isEmpty()) {
            return deny(DenialReason.NO_MATCHING_GRANT);
        }

        boolean matched = grants.stream()
                .filter(Objects::nonNull)
                .filter(grant -> subjectId.equals(grant.subjectId()))
                .filter(grant -> permission.equals(grant.permission()))
                .filter(grant -> grant.activeAt(now))
                .anyMatch(grant -> grant.scope().covers(target));
        return matched ? allow() : deny(DenialReason.NO_MATCHING_GRANT);
    }

    /**
     * A grantor may delegate only a permission they themselves hold and only within
     * the scope of both that grant and an active admin.roles.assign grant.
     */
    public static Decision canDelegate(
            String grantorId,
            String targetSubjectId,
            String permission,
            ResourceScope target,
            Collection<AdminGrant> grants,
            Instant now) {
        if (grantorId == null || grantorId.isBlank()
                || targetSubjectId == null || targetSubjectId.isBlank()) {
            return deny(DenialReason.MISSING_SUBJECT);
        }
        if (grantorId.equals(targetSubjectId)) {
            return deny(DenialReason.NO_MATCHING_GRANT);
        }
        Decision delegationAuthority = evaluate(
                grantorId, "admin.roles.assign", target, grants, now);
        if (!delegationAuthority.allowed()) {
            return delegationAuthority;
        }
        return evaluate(grantorId, permission, target, grants, now);
    }

    private static Decision allow() {
        return new Decision(Outcome.ALLOW, DenialReason.NONE);
    }

    private static Decision deny(DenialReason reason) {
        return new Decision(Outcome.DENY, reason);
    }

    private static void requireText(String value, String name) {
        if (value == null || value.isBlank()) {
            throw new IllegalArgumentException(name + " is required");
        }
    }
}
