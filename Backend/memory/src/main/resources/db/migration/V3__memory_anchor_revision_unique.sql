-- Anchor revisions were numbered as "rows so far + 1" without a constraint, so two concurrent refinements of one
-- memory could take the same revision. Renumber any such duplicates (oldest first), then make the number unique so
-- the service can detect a lost race and take the next one.
UPDATE memory_anchor_history AS history
SET revision = ranked.position,
    anchor = jsonb_set(history.anchor, '{revision}', to_jsonb(ranked.position))
FROM (
    SELECT event_id,
           ROW_NUMBER() OVER (PARTITION BY memory_id ORDER BY revision, recorded_at, event_id)::integer AS position
    FROM memory_anchor_history
) AS ranked
WHERE history.event_id = ranked.event_id
  AND history.revision <> ranked.position;

DROP INDEX memory_anchor_history_memory_idx;
CREATE UNIQUE INDEX memory_anchor_history_revision_uq ON memory_anchor_history (memory_id, revision);
