# Identity Admin Policy Primitives

> **Status:** Implemented as pure Java policy primitives only. No admin persistence, REST endpoints, operator provisioning or production authorization integration is enabled by this change.

## Scope

The Identity module now contains:

- `AdminAccessPolicy`: a deny-by-default evaluator for a trusted subject, permission, domain-resolved resource scope, trusted grant collection and server time.
- `AdminApprovalPolicy`: a validator for server-owned approval evidence, requiring an independent approver, approved state, unexpired evidence and an unchanged SHA-256 action-payload digest.
- Unit tests for tenant isolation, platform-scope coverage, inactive/expired grants, unknown permissions, unsupported scopes, delegation limits, approval separation of duties, expiry and payload mutation.

These classes are deliberately framework-free. They do not load grants, issue invitations, persist approvals, write audit events, inspect JWT role claims or expose HTTP routes.

## Authorization behavior

### Scope semantics

- `PLATFORM` grants cover all supported narrower scopes.
- `TENANT`, `JURISDICTION` and `RESOURCE` grants cover only the same scope type and exact scope identifier.
- Non-platform scopes require a non-empty identifier; platform scope must not carry an identifier.
- The evaluator never infers tenant, jurisdiction or resource ownership. The owning domain must resolve it from trusted data.

### Permission catalogue

The initial keys are aligned with the proposal in `docs/admin-identity-and-access.md`. The policy rejects unknown keys and scope types that are not supported for a permission. The catalogue remains version-controlled code; it is not proof of access and must be reconciled with each domain API before integration.

### Delegation

`canDelegate` requires all of the following:
1. Grantor and recipient are distinct principals.
2. Grantor holds `admin.roles.assign` over the requested scope.
3. Grantor independently holds the permission being delegated over that same scope.

This is a policy primitive, not a complete grant-creation transaction. A future application service must additionally enforce approval, optimistic versioning, last-owner protection, reason capture, idempotency and durable audit.

### Independent approval

The approval policy permits execution only when:
- requester and approver are distinct;
- status is `APPROVED`;
- expiry is strictly after server time;
- the approved payload digest exactly matches the requested action digest.

The policy validates SHA-256 hexadecimal digest shape but does not compute or persist the digest. The future application layer must canonicalize the complete action payload server-side and bind the approval record to it.

## Integration rules

- Preserve the current identity/session JWT. Do not add long-lived admin roles to it.
- Supply grants only from a trusted durable repository; never from request headers, query parameters or browser state.
- Resolve target scope in the owning domain before calling the evaluator.
- Each domain service remains responsible for its own authorization and business invariants.
- Unknown state, unavailable grant storage, missing scope or invalid approval must deny.
- Do not cache grants until revocation invalidation and bounded staleness are explicitly implemented and tested.

## Still required before production use

1. Choose and implement durable persistence/migrations consistent with the actual deployment database.
2. Confirm durable identity-account references and transaction boundaries.
3. Implement grant/role repositories and operator profile lifecycle.
4. Implement transactional audit/outbox persistence and fail-closed behavior for high-impact mutations.
5. Add authenticated REST resources only after the repository and authorization integration exists.
6. Implement bootstrap/recovery, invitation, step-up authentication, approval lifecycle, session revocation and last-owner protection.
7. Add resource-server integration tests for anonymous, non-operator, wrong-permission, wrong-scope, revoked-grant and audit-failure paths.

Until these gates are met, the policy classes must not be wired into live admin endpoints.


## UX-A6 persistence foundation

The Identity module now includes a PostgreSQL/Flyway V1 schema for operator profiles, permission and role catalogues, scoped grants, approval evidence, append-only audit events and outbox delivery state. `AdminAuditWriter` inserts an audit record and its outbox reference in one transaction, with server-generated IDs/timestamps and an allowlist for metadata. This does not yet persist or execute grant/approval workflows, and no admin endpoint invokes the writer. See [admin-persistence-and-audit.md](admin-persistence-and-audit.md).

The current account/session model remains in-memory, so operator subject IDs are logical references rather than database foreign keys to accounts. Dev/test datasource activation remains disabled; PostgreSQL migration and integration tests still need to be exercised in a database-enabled environment.
