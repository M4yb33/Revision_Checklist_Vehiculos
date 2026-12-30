-- Historical item definitions were mutable before version membership existed.
-- Do not manufacture historical snapshots from the change log.
DO $$
DECLARE
    version_count BIGINT;
    first_version INTEGER;
    last_version INTEGER;
    item_count BIGINT;
    initial_change_count BIGINT;
    non_initial_changes BIGINT;
BEGIN
    SELECT COUNT(*), MIN(num_cvr), MAX(num_cvr)
      INTO version_count, first_version, last_version
      FROM checklist_versions;

    SELECT COUNT(*) INTO item_count FROM checklist_items;
    SELECT COUNT(*) INTO initial_change_count
      FROM checklist_changes changes
      JOIN checklist_versions versions ON versions.id_cvr = changes.id_cvr_fk
     WHERE versions.num_cvr = 1;
    SELECT COUNT(*) INTO non_initial_changes
      FROM checklist_changes changes
      JOIN checklist_versions versions ON versions.id_cvr = changes.id_cvr_fk
     WHERE versions.num_cvr <> 1 OR changes.typ_cch <> 'ADDED';

    IF version_count <> 1
       OR first_version <> 1
       OR last_version <> 1
       OR initial_change_count <> item_count
       OR non_initial_changes <> 0 THEN
        RAISE EXCEPTION 'Cannot create exact checklist snapshots: existing checklist history is not reconstructible. Reconcile checklist_versions/checklist_changes before applying V4.';
    END IF;
END $$;

ALTER TABLE checklist_versions
    ADD COLUMN des_cvr VARCHAR(500) NOT NULL DEFAULT 'Carga inicial del checklist';

CREATE TABLE checklist_version_items (
    id_cvi    BIGSERIAL PRIMARY KEY,
    id_cvr_fk BIGINT NOT NULL,
    id_cit_fk BIGINT NOT NULL,
    CONSTRAINT uq_checklist_version_items_id_cvr_fk_id_cit_fk
        UNIQUE (id_cvr_fk, id_cit_fk),
    CONSTRAINT fk_checklist_version_items_id_cvr_fk
        FOREIGN KEY (id_cvr_fk) REFERENCES checklist_versions (id_cvr),
    CONSTRAINT fk_checklist_version_items_id_cit_fk
        FOREIGN KEY (id_cit_fk) REFERENCES checklist_items (id_cit)
);

CREATE INDEX idx_checklist_version_items_id_cit_fk
    ON checklist_version_items (id_cit_fk);

INSERT INTO checklist_version_items (id_cvr_fk, id_cit_fk)
SELECT changes.id_cvr_fk, changes.id_cit_fk
  FROM checklist_changes changes
  JOIN checklist_versions versions ON versions.id_cvr = changes.id_cvr_fk
 WHERE versions.num_cvr = 1;

ALTER TABLE inspection_details
    ADD COLUMN rec_idt TIMESTAMP;

ALTER TABLE incidents
    ADD COLUMN cre_inc TIMESTAMP,
    ADD COLUMN id_usr_rec_fk BIGINT;

ALTER TABLE incidents
    ADD CONSTRAINT fk_incidents_id_usr_rec_fk
        FOREIGN KEY (id_usr_rec_fk) REFERENCES users (id_usr);

CREATE INDEX idx_incidents_id_usr_rec_fk
    ON incidents (id_usr_rec_fk);

-- New writes must include registration audit. Existing rows remain readable;
-- their registration timestamp/actor cannot be inferred reliably.
ALTER TABLE inspection_details
    ADD CONSTRAINT ck_inspection_details_rec_idt_required
        CHECK (rec_idt IS NOT NULL) NOT VALID;

ALTER TABLE incidents
    ADD CONSTRAINT ck_incidents_audit_required
        CHECK (cre_inc IS NOT NULL AND id_usr_rec_fk IS NOT NULL) NOT VALID;
