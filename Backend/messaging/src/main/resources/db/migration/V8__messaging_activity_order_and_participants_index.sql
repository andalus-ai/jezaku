-- Thread activity is read back in the order it was recorded; created_at alone can tie, so keep a sequence.
alter table messaging_activity
    add column seq bigserial;

create index idx_messaging_activity_thread_seq
    on messaging_activity (thread_id, seq);

-- A user's threads are found by participant membership.
create index idx_messaging_threads_participants
    on messaging_threads using gin (participant_ids jsonb_path_ops);
