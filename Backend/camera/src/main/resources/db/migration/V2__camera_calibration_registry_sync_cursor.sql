-- S26: give every durable registry event a globally ordered synchronization cursor.
-- PostgreSQL identity values are monotonic but may contain gaps after rolled-back transactions.
ALTER TABLE camera_calibration_registry_event
    ADD COLUMN event_sequence BIGINT GENERATED ALWAYS AS IDENTITY;

CREATE UNIQUE INDEX uq_camera_calibration_registry_event_sequence
    ON camera_calibration_registry_event(event_sequence);

CREATE INDEX idx_camera_calibration_registry_event_sync
    ON camera_calibration_registry_event(event_sequence);
