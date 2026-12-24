-- ==============================================================================
-- V3: Enforce 10-digit Ecuadorian cedula format on users.nid_usr and make
--     legacy users.unm_usr nullable (login uses nid_usr exclusively).
-- Preserves all existing data without modifying V1 or V2.
-- ==============================================================================

ALTER TABLE users
    ALTER COLUMN nid_usr TYPE VARCHAR(10);

ALTER TABLE users
    ADD CONSTRAINT ck_users_nid_usr_format CHECK (nid_usr ~ '^[0-9]{10}$');

ALTER TABLE users
    ALTER COLUMN unm_usr DROP NOT NULL;
