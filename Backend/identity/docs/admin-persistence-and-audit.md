# Identity Admin Persistence and Audit Foundation

> **Status:** UX-A6 initial durable foundation implemented in source. PostgreSQL schema and transactional audit/outbox writer are present. Grant lifecycle services, repositories, approval orchestration, outbox dispatch, account persistence and protected admin endpoints are not implemented.

## 1. Persistence decision

Identity now follows the PostgreSQL/Flyway/Narayana pattern already used by the Safety and Commerce services. The module adds the Quarkus JDBC PostgreSQL, Flyway PostgreSQL and Narayana transaction extensions.

Production configuration uses:
- `JEZAKU_DB_URL` (default: `jdbc:postgresql://localhost:5432/jezaku_identity`)
- `JEZAKU_DB_USERNAME` (default: `jezaku`)
- `JEZAKU_DB_PASSWORD` (default: `jezaku`)

The production profile validates and applies migrations at startup. Dev and test profiles explicitly keep the datasource inactive and Flyway startup migration disabled until their database/test-fixture lifecycle is configured. Do not copy the development defaults into a production secret store.

Identity uses a dedicated database/schema boundary. Do not point it at a shared database schema without an explicit deployment decision and migration review.

## 2. V1 schema

Migration: `src/main/resources/db/migration/V1__admin_access_and_audit.sql`.

| Table | Purpose |
|---|---|
| `admin_operator_profile` | Operator lifecycle profile keyed by the existing identity subject ID |
| `admin_permission` | Stable permission catalogue and policy version |
| `admin_role` | Versioned role definition |
| `admin_role_permission` | Role-to-permission mapping |
| `admin_grant` | Subject, role, scope, lifecycle, validity, grantor, reason, approval and optimistic version |
| `admin_approval` | Independent approval evidence bound to a SHA-256 payload digest |
| `admin_audit_event` | Append-only administrative audit record |
| `admin_outbox_event` | Retry/lease state for publishing audit event references |

Constraints cover role/permission references, grant scope shape, grant lifecycle, approval requester/approver separation, digest format, audit outcomes, and event/outbox uniqueness. Indexes support subject/grant, scope, pending approval, audit time and outbox dispatch lookups.

Identity accounts are now stored in PostgreSQL (`V2__identity_accounts_sessions.sql`), but `subject_id` and grantor/actor IDs are still logical references, not database foreign keys to `identity_account`. The operator profile primary key prevents duplicate profiles; a follow-up migration must add the appropriate FK and a safe backfill/rollout plan before claiming referential integrity.

## 3. Transactional audit writer

`admin/AdminAuditWriter` appends one audit event and its outbox reference in a single `@Transactional` method. A failure in either insert raises an exception and rolls back the transaction. IDs and timestamps are server-generated.

The writer:
- validates required identifiers, bounded lengths, supported outcomes and scope shape;
- accepts only a small allowlist of metadata keys (`workflow`, `policyDecision`, `resourceKind`, `changeVersion`, `sourceService`);
- stores allowlisted metadata as JSONB;
- never accepts arbitrary request bodies, tokens, credentials, camera media or raw private content;
- inserts an outbox reference for later idempotent delivery.

Callers must supply a trusted authenticated actor and domain-resolved scope. The writer does not authenticate requests, resolve scopes, authorize permissions, or decide whether an action should proceed. It is not yet wired into a privileged mutation because no admin mutation endpoint exists.

The database trigger rejects application-level UPDATE/DELETE statements against audit rows. Database administrators can still perform privileged maintenance; production access control, backups, retention and partitioning remain operational responsibilities.

## 4. Outbox lifecycle (next implementation)

The outbox table provides event ID uniqueness, availability time, attempt count, lease owner/expiry, published timestamp and bounded error code. A dispatcher is not included in UX-A6.

The future dispatcher must claim work with a concurrency-safe lease (for example `FOR UPDATE SKIP LOCKED`), publish an immutable event envelope, mark completion only after delivery, retry with bounded backoff, and tolerate duplicate delivery using `event_id` as the idempotency key. It must never mutate or delete the audit event itself.

## 5. Production gates still open

- Add the foreign keys from operator profiles and grants to `identity_account` (with a safe backfill) before relying on profile/account referential integrity. Account and session storage is already in PostgreSQL.
- Add repository/service methods for operator profiles, roles, grants and approvals with optimistic locking and server-side scope resolution.
- Seed the permission catalogue and role definitions through reviewed, versioned migrations; no implicit superuser or default operator is created by V1.
- Add transaction integration tests proving audit failure rolls back privileged state changes, unique/FK constraints behave as expected, and concurrent grant/approval updates reject stale versions.
- Add Testcontainers PostgreSQL tests and CI coverage; no database-backed test has been run for this slice.
- Implement an outbox dispatcher and operational dead-letter/replay procedure.
- Add DB least-privilege roles: runtime app can insert audit and update outbox delivery state but cannot update/delete audit events or alter schema.
- Define retention, partitioning, encrypted backups, restore drills, monitoring and audit export controls.
- Wire policy evaluation and audit into endpoints only after authentication, scope resolution, approval and persistence boundaries are tested.

## 6. Verification

The implementation was committed to the repository, but Maven compilation, migration execution and PostgreSQL integration tests have not been run in this environment.

From `Backend/`, validate with:

```bash
./mvnw -pl identity -am test
```

Then run Identity against a disposable PostgreSQL database with the production migration profile/configuration and verify the V1 schema before deploying.
