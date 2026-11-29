# Admin Workflow Integration Contract

> **Status:** UX-A4 integration inventory. This document distinguishes existing domain APIs from planned administrative workflows. It does not claim that operator management or moderation workflows are implemented.

## 1. Current integration findings

The Flutter admin client is `UI/jezaku_admin/`. Existing Quarkus services remain the authority for their domains. The console must not read service databases directly or treat client-side capability checks as authorization.

| Admin journey | Domain owner | Verified current contract | Admin UI posture |
|---|---|---|---|
| Operator directory and profile | Identity | No admin operator endpoints documented; current identity admin design is explicitly future work | Unavailable; do not show mock operators |
| Role catalogue and scoped grants | Identity | No runtime role/grant API; no production grant persistence | Unavailable; no client-side role editor |
| Operator suspension and session revocation | Identity | No admin lifecycle endpoint documented | Unavailable |
| Approval requests for privilege changes | Identity / owning domain | Design requirements exist; no durable admin approval API documented | Read-only approval presentation only; no approval action |
| Report queue, moderation decisions and appeals | Safety / media according to content owner | No moderation queue/decision API verified in the inspected Safety API contract | Unavailable; do not invent `/reports` endpoints |
| Spatial restriction inspection and mutation | Safety | Documented `/safety/spatial/restrictions`, update, revoke and history endpoints | Contract exists, but no admin UI client integration in this slice |
| Authority onboarding and grant provisioning | Safety | Explicitly out-of-band; not exposed by the spatial restriction API | Unavailable; never expose self-service authority provisioning |
| Merchant and campaign workflows | Commerce | Must be verified against Commerce API before integration | Not connected in this slice |

## 2. Identity integration prerequisites

Before enabling operator or grant management:

1. Select durable persistence and migrations for operator profiles, role definitions, scoped grants, approvals and audit/outbox records.
2. Define trusted operator bootstrap, recovery, invitation and step-up authentication.
3. Resolve active grants and target resource scope on the server for every privileged request.
4. Prevent self-escalation and enforce delegation limits.
5. Require distinct requester and approver principals for high-impact changes.
6. Bind approval to an immutable action payload/version; payload changes invalidate approval.
7. Define revocation and cache invalidation semantics across service instances.
8. Add authorization, cross-scope denial, concurrency and audit integration tests.

The existing identity JWT remains an identity/session token, not an authoritative admin-role token. Do not add a long-lived role list to it as a shortcut.

## 3. Safety integration prerequisites

The existing Safety API documents spatial restriction operations under `/safety/spatial`. Mutations require a verified, provisioned authority principal and server-resolved jurisdiction grants. The API does not provide authority onboarding or grant management.

Before exposing restriction controls in Admin:

- verify the current endpoint implementation and request/response DTOs against `Backend/safety/API.md`;
- establish how an operator identity is mapped to a verified authority principal;
- resolve jurisdiction scope from trusted server-side authority data;
- preserve optimistic version checks and required revocation reasons;
- render restriction history only to authorized callers;
- audit all successful and denied privileged operations;
- fail closed when authorization or policy state cannot be established.

Do not conflate spatial restriction administration with user-generated-content moderation. Report queues, takedowns, appeals and content decisions require their own verified contracts.

## 4. UI capability and approval components

UX-A4 adds two presentation primitives:

- `AdminPermissionGate`: renders granted, denied or unknown capability states. Its input must come from a trusted session/capability response. It is not a security boundary.
- `AdminApprovalPanel`: presents a server-owned approval record and highlights requester/approver equality or a changed action payload. It cannot create, approve, reject or execute an approval.

Every backend endpoint must independently authenticate, authorize, validate resource scope, apply domain invariants, enforce approval/step-up policy and persist audit evidence.

## 5. Release gates

A workflow is not live until all are true:

- documented versioned contract exists in the owning service;
- identity and scoped authorization are enforced server-side;
- data persistence and audit behavior are durable;
- UI loading, empty, stale, forbidden and failure states are covered;
- tests include cross-scope denial and approval invalidation;
- operator runbooks, retention and incident handling are documented;
- Flutter and owning backend module checks pass.
