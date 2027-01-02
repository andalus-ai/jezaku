-- Accounts, sessions, guardian links and trusted devices.
-- Email and username are stored normalized (lower case) by the service; the unique indexes make registration safe
-- under concurrent requests. Passwords are stored only as the encoded hash. Refresh tokens are stored only as a SHA-256
-- hash and access tokens are not stored at all (they are signed JWTs matched to a session by id).

create table identity_account (
    user_id varchar(80) primary key,
    email varchar(320) not null,
    username varchar(64) not null,
    password_hash text not null,
    display_name varchar(200) not null,
    age_band varchar(16) not null,
    status varchar(16) not null,
    email_verified boolean not null default false,
    guardian_user_id varchar(80) references identity_account(user_id),
    created_at timestamptz not null,
    updated_at timestamptz not null,
    constraint uq_identity_account_email unique (email),
    constraint uq_identity_account_username unique (username),
    constraint chk_identity_account_age_band check (age_band in ('adult', 'teen', 'child', 'unknown')),
    constraint chk_identity_account_status check (status in ('active', 'suspended', 'deleted')),
    constraint chk_identity_account_updated_after_created check (updated_at >= created_at)
);

create index idx_identity_account_guardian
    on identity_account (guardian_user_id)
    where guardian_user_id is not null;

create table identity_session (
    session_id varchar(80) primary key,
    user_id varchar(80) not null references identity_account(user_id),
    refresh_token_hash varchar(64) not null,
    device_id varchar(200) not null default '',
    issued_at timestamptz not null,
    expires_at timestamptz not null,
    refresh_expires_at timestamptz not null,
    revoked boolean not null default false,
    constraint uq_identity_session_refresh_token unique (refresh_token_hash),
    constraint chk_identity_session_expiry check (expires_at >= issued_at and refresh_expires_at >= issued_at)
);

create index idx_identity_session_user_issued
    on identity_session (user_id, issued_at desc);

create table identity_guardian_link (
    link_id varchar(80) primary key,
    child_user_id varchar(80) not null references identity_account(user_id),
    guardian_user_id varchar(80) references identity_account(user_id),
    guardian_email varchar(320) not null,
    note varchar(1000) not null default '',
    status varchar(16) not null,
    created_at timestamptz not null,
    updated_at timestamptz not null,
    constraint chk_identity_guardian_link_status check (status in ('pending', 'approved')),
    constraint chk_identity_guardian_link_updated_after_created check (updated_at >= created_at)
);

create index idx_identity_guardian_link_child
    on identity_guardian_link (child_user_id, created_at desc);

create index idx_identity_guardian_link_guardian
    on identity_guardian_link (guardian_user_id, created_at desc)
    where guardian_user_id is not null;

create table identity_trusted_device (
    user_id varchar(80) not null references identity_account(user_id),
    device_id varchar(200) not null,
    platform varchar(16) not null,
    device_name varchar(200) not null,
    trusted boolean not null,
    created_at timestamptz not null,
    updated_at timestamptz not null,
    primary key (user_id, device_id),
    constraint chk_identity_trusted_device_platform check (platform in ('ios', 'android', 'web', 'macos')),
    constraint chk_identity_trusted_device_updated_after_created check (updated_at >= created_at)
);

create index idx_identity_trusted_device_user_updated
    on identity_trusted_device (user_id, updated_at desc);
