-- ==============================================================================
-- V4: Add mandatory first-login password change flag (mcp_usr) to users.
-- Existing accounts default to FALSE; newly provisioned accounts with a
-- temporary password should be inserted with mcp_usr = TRUE.
-- Preserves V1, V2, V3 and all existing data.
-- ==============================================================================

ALTER TABLE users
    ADD COLUMN mcp_usr BOOLEAN NOT NULL DEFAULT FALSE;
