-- Administrative identity, grants, approvals, audit and outbox foundation.
-- Account IDs intentionally remain logical references until Identity account storage is migrated.

CREATE TABLE admin_operator_profile (
    subject_id       varchar(128) PRIMARY KEY,
    status           varchar(24) NOT NULL DEFAULT 'ACTIVE'
                     CHECK (status IN ('ACTIVE', 'SUSPENDED', 'REVOKED')),
    provisioning_source varchar(64) NOT NULL,
    created_at       timestamptz NOT NULL DEFAULT now(),
    updated_at       timestamptz NOT NULL DEFAULT now(),
    version          bigint NOT NULL DEFAULT 0 CHECK (version >= 0)
);

CREATE TABLE admin_permission (
    permission_key   varchar(160) PRIMARY KEY,
    description      varchar(500) NOT NULL,
    policy_version   varchar(32) NOT NULL,
    enabled          boolean NOT NULL DEFAULT true,
    created_at       timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE admin_role (
    role_key         varchar(100) PRIMARY KEY,
    display_name     varchar(160) NOT NULL,
    description      varchar(500) NOT NULL,
    status           varchar(24) NOT NULL DEFAULT 'ACTIVE'
                     CHECK (status IN ('ACTIVE', 'DISABLED')),
    definition_version integer NOT NULL DEFAULT 1 CHECK (definition_version > 0),
    created_at       timestamptz NOT NULL DEFAULT now(),
    updated_at       timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE admin_role_permission (
    role_key         varchar(100) NOT NULL REFERENCES admin_role(role_key),
    permission_key   varchar(160) NOT NULL REFERENCES admin_permission(permission_key),
    created_at       timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (role_key, permission_key)
);

CREATE TABLE admin_approval (
    approval_id      uuid PRIMARY KEY,
    action_type      varchar(160) NOT NULL,
    requested_payload_digest char(64) NOT NULL
                     CHECK (requested_payload_digest ~ '^[a-fA-F0-9]{64}$'),
    approved_payload_digest char(64)
                     CHECK (approved_payload_digest IS NULL OR approved_payload_digest ~ '^[a-fA-F0-9]{64}$'),
    requester_id     varchar(128) NOT NULL,
    approver_id      varchar(128),
    status           varchar(24) NOT NULL
                     CHECK (status IN ('PENDING', 'APPROVED', 'REJECTED', 'EXPIRED', 'INVALIDATED')),
    reason           varchar(500),
    expires_at       timestamptz NOT NULL,
    created_at       timestamptz NOT NULL DEFAULT now(),
    decided_at       timestamptz,
    version          bigint NOT NULL DEFAULT 0 CHECK (version >= 0),
    CHECK (approver_id IS NULL OR requester_id <> approver_id),
    CHECK (status <> 'APPROVED' OR (approver_id IS NOT NULL AND approved_payload_digest IS NOT NULL AND decided_at IS NOT NULL))
);
CREATE INDEX admin_approval_pending_expiry_idx ON admin_approval (expires_at) WHERE status = 'PENDING';
CREATE INDEX admin_approval_requester_idx ON admin_approval (requester_id, created_at DESC);

CREATE TABLE admin_grant (
    grant_id         uuid PRIMARY KEY,
    subject_id       varchar(128) NOT NULL REFERENCES admin_operator_profile(subject_id),
    role_key         varchar(100) NOT NULL REFERENCES admin_role(role_key),
    scope_type       varchar(24) NOT NULL
                     CHECK (scope_type IN ('PLATFORM', 'TENANT', 'JURISDICTION', 'RESOURCE')),
    scope_id         varchar(256),
    status           varchar(24) NOT NULL DEFAULT 'ACTIVE'
                     CHECK (status IN ('ACTIVE', 'SUSPENDED', 'REVOKED')),
    granted_by       varchar(128) NOT NULL,
    granted_at       timestamptz NOT NULL DEFAULT now(),
    valid_from       timestamptz NOT NULL DEFAULT now(),
    expires_at       timestamptz,
    revoked_at       timestamptz,
    reason           varchar(500) NOT NULL,
    approval_id      uuid REFERENCES admin_approval(approval_id),
    version          bigint NOT NULL DEFAULT 0 CHECK (version >= 0),
    CHECK ((scope_type = 'PLATFORM' AND scope_id IS NULL) OR
           (scope_type <> 'PLATFORM' AND scope_id IS NOT NULL AND length(btrim(scope_id)) > 0)),
    CHECK (expires_at IS NULL OR expires_at > valid_from),
    CHECK ((status = 'REVOKED' AND revoked_at IS NOT NULL) OR status <> 'REVOKED')
);
CREATE INDEX admin_grant_subject_status_idx ON admin_grant (subject_id, status, valid_from, expires_at);
CREATE INDEX admin_grant_scope_idx ON admin_grant (scope_type, scope_id, status);
CREATE INDEX admin_grant_role_idx ON admin_grant (role_key, status);

CREATE TABLE admin_audit_event (
    event_id         uuid PRIMARY KEY,
    schema_version   integer NOT NULL CHECK (schema_version > 0),
    occurred_at      timestamptz NOT NULL,
    actor_subject_id varchar(128) NOT NULL,
    client_id        varchar(100) NOT NULL,
    action           varchar(160) NOT NULL,
    target_type      varchar(100),
    target_id        varchar(256),
    scope_type       varchar(24),
    scope_id         varchar(256),
    outcome          varchar(16) NOT NULL CHECK (outcome IN ('ALLOWED', 'DENIED', 'FAILED')),
    reason_code      varchar(100) NOT NULL,
    justification    varchar(500),
    request_id       varchar(128),
    approval_id      uuid REFERENCES admin_approval(approval_id),
    policy_version   varchar(32) NOT NULL,
    safe_metadata    jsonb NOT NULL DEFAULT '{}'::jsonb,
    CHECK ((scope_type IS NULL AND scope_id IS NULL) OR
           (scope_type = 'PLATFORM' AND scope_id IS NULL) OR
           (scope_type IN ('TENANT', 'JURISDICTION', 'RESOURCE') AND scope_id IS NOT NULL)
    )
);
CREATE INDEX admin_audit_actor_time_idx ON admin_audit_event (actor_subject_id, occurred_at DESC);
CREATE INDEX admin_audit_action_time_idx ON admin_audit_event (action, occurred_at DESC);
CREATE INDEX admin_audit_scope_time_idx ON admin_audit_event (scope_type, scope_id, occurred_at DESC);
CREATE INDEX admin_audit_request_idx ON admin_audit_event (request_id) WHERE request_id IS NOT NULL;

-- Audit is append-only for the application role. Retention/partition maintenance is an operator-level
-- database procedure, never an application update/delete endpoint.
CREATE FUNCTION prevent_admin_audit_mutation() RETURNS trigger AS $$
BEGIN
    RAISE EXCEPTION 'admin_audit_event is append-only';
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER admin_audit_no_update
    BEFORE UPDATE OR DELETE ON admin_audit_event
    FOR EACH ROW EXECUTE FUNCTION prevent_admin_audit_mutation();

CREATE TABLE admin_outbox_event (
    outbox_id        uuid PRIMARY KEY,
    event_id         uuid NOT NULL UNIQUE REFERENCES admin_audit_event(event_id),
    event_type       varchar(160) NOT NULL,
    created_at       timestamptz NOT NULL DEFAULT now(),
    available_at     timestamptz NOT NULL DEFAULT now(),
    published_at     timestamptz,
    attempts         integer NOT NULL DEFAULT 0 CHECK (attempts >= 0),
    lease_owner      varchar(128),
    lease_until      timestamptz,
    last_error_code  varchar(100),
    CHECK ((lease_owner IS NULL AND lease_until IS NULL) OR
           (lease_owner IS NOT NULL AND lease_until IS NOT NULL))
);
CREATE INDEX admin_outbox_dispatch_idx ON admin_outbox_event (available_at, created_at)
    WHERE published_at IS NULL;
