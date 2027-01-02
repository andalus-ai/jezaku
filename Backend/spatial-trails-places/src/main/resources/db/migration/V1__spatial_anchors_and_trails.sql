-- Anchors, completed trails and saved trails.
-- Anchor visibility is enforced by the queries of the service: 'public' is visible to everyone, 'friends' and
-- 'private' only to the owner (there is no friend graph in this service, so 'friends' fails closed).
-- The place catalog has no authoring or ingestion path yet and is not stored here.

create table spatial_anchor (
    anchor_id varchar(80) primary key,
    owner_id varchar(120) not null,
    title varchar(200) not null,
    media_url varchar(2048) not null default '',
    latitude double precision not null,
    longitude double precision not null,
    altitude_meters double precision,
    heading_degrees double precision,
    visibility varchar(16) not null,
    place_id varchar(120),
    created_at timestamptz not null,
    constraint chk_spatial_anchor_latitude check (latitude between -90 and 90),
    constraint chk_spatial_anchor_longitude check (longitude between -180 and 180),
    constraint chk_spatial_anchor_visibility check (visibility in ('public', 'friends', 'private'))
);

create index idx_spatial_anchor_position on spatial_anchor (latitude, longitude);
create index idx_spatial_anchor_place on spatial_anchor (place_id) where place_id is not null;
create index idx_spatial_anchor_owner on spatial_anchor (owner_id, created_at desc);

create table spatial_trail (
    trail_id varchar(80) primary key,
    user_id varchar(120) not null,
    title varchar(200) not null,
    source varchar(48) not null,
    memory_ids text[] not null,
    started_at timestamptz not null,
    finished_at timestamptz not null,
    elapsed_seconds bigint not null,
    source_wall_id varchar(160),
    constraint chk_spatial_trail_finished_after_started check (finished_at >= started_at),
    constraint chk_spatial_trail_elapsed check (elapsed_seconds >= 0),
    constraint chk_spatial_trail_stops check (cardinality(memory_ids) >= 2)
);

create index idx_spatial_trail_user_finished on spatial_trail (user_id, finished_at desc);
create index idx_spatial_trail_stops on spatial_trail using gin (memory_ids);

create table spatial_saved_trail (
    user_id varchar(120) not null,
    trail_id varchar(80) not null references spatial_trail(trail_id) on delete cascade,
    saved_at timestamptz not null default now(),
    primary key (user_id, trail_id)
);
