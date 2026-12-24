-- One database per service: services never read each other's tables (see docs/architecture.md).
-- Runs once, when the data volume is first created.
CREATE DATABASE jezaku_memory;
CREATE DATABASE jezaku_identity;
CREATE DATABASE jezaku_commerce;
-- The safety service's default URL (JEZAKU_DB_URL) points at a database named "jezaku".
CREATE DATABASE jezaku;
