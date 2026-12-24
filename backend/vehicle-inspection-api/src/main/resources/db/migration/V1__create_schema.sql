-- ==============================================================================
-- V1: Base schema for the vehicle inspection checklist system
-- Creation order follows referential dependencies (no ON DELETE CASCADE)
-- Column convention: <3-letter attr>_<3-letter table code>, FKs <ref_key>_fk
-- ==============================================================================

-- 1. BRANCHES (bra)
CREATE TABLE branches (
    id_bra  BIGSERIAL PRIMARY KEY,
    nam_bra VARCHAR(100) NOT NULL,
    adr_bra VARCHAR(200) NOT NULL
);

-- 2. DEPARTMENTS (dep)
CREATE TABLE departments (
    id_dep    BIGSERIAL PRIMARY KEY,
    nam_dep   VARCHAR(100) NOT NULL,
    mgr_dep   VARCHAR(120),
    id_bra_fk BIGINT NOT NULL,
    CONSTRAINT fk_departments_id_bra_fk
        FOREIGN KEY (id_bra_fk) REFERENCES branches (id_bra)
);

CREATE INDEX idx_departments_id_bra_fk ON departments (id_bra_fk);

-- 3. VEHICLES (veh)
CREATE TABLE vehicles (
    id_veh  BIGSERIAL PRIMARY KEY,
    num_veh VARCHAR(30)  NOT NULL,
    plt_veh VARCHAR(20)  NOT NULL,
    mod_veh VARCHAR(100) NOT NULL,
    chs_veh VARCHAR(50)  NOT NULL,
    col_veh VARCHAR(40)  NOT NULL,
    yea_veh INTEGER      NOT NULL,
    sta_veh VARCHAR(20)  NOT NULL,
    reg_veh DATE         NOT NULL,
    eng_veh VARCHAR(50)  NOT NULL,
    cap_veh INTEGER      NOT NULL,
    CONSTRAINT uq_vehicles_num_veh UNIQUE (num_veh),
    CONSTRAINT uq_vehicles_plt_veh UNIQUE (plt_veh),
    CONSTRAINT ck_vehicles_sta_veh CHECK (sta_veh IN ('ACTIVE', 'INACTIVE')),
    CONSTRAINT ck_vehicles_cap_veh CHECK (cap_veh > 0)
);

-- 4. DRIVERS (drv)
CREATE TABLE drivers (
    id_drv  BIGSERIAL PRIMARY KEY,
    nid_drv VARCHAR(20) NOT NULL,
    fnm_drv VARCHAR(50) NOT NULL,
    mnm_drv VARCHAR(50),
    lnm_drv VARCHAR(50) NOT NULL,
    slm_drv VARCHAR(50),
    lic_drv VARCHAR(30) NOT NULL,
    CONSTRAINT uq_drivers_nid_drv UNIQUE (nid_drv)
);

-- 5. USERS (usr)
CREATE TABLE users (
    id_usr  BIGSERIAL PRIMARY KEY,
    nid_usr VARCHAR(20)  NOT NULL,
    fnm_usr VARCHAR(50)  NOT NULL,
    mnm_usr VARCHAR(50),
    lnm_usr VARCHAR(50)  NOT NULL,
    slm_usr VARCHAR(50),
    phn_usr VARCHAR(20),
    eml_usr VARCHAR(120) NOT NULL,
    unm_usr VARCHAR(50)  NOT NULL,
    pwd_usr VARCHAR(100) NOT NULL,
    rol_usr VARCHAR(20)  NOT NULL,
    sta_usr VARCHAR(20)  NOT NULL,
    CONSTRAINT uq_users_nid_usr UNIQUE (nid_usr),
    CONSTRAINT uq_users_unm_usr UNIQUE (unm_usr),
    CONSTRAINT ck_users_rol_usr CHECK (rol_usr IN ('INSPECTOR')),
    CONSTRAINT ck_users_sta_usr CHECK (sta_usr IN ('ACTIVE', 'INACTIVE'))
);

-- 6. CHECKLIST_ITEMS (cit)
CREATE TABLE checklist_items (
    id_cit  BIGSERIAL PRIMARY KEY,
    num_cit INTEGER      NOT NULL,
    des_cit VARCHAR(200) NOT NULL,
    sta_cit VARCHAR(20)  NOT NULL,
    CONSTRAINT ck_checklist_items_num_cit CHECK (num_cit > 0),
    CONSTRAINT ck_checklist_items_sta_cit CHECK (sta_cit IN ('ACTIVE', 'INACTIVE'))
);

-- 7. CHECKLIST_VERSIONS (cvr)
-- id_usr_cre_fk allows NULL for the initial version 1 checklist seed.
CREATE TABLE checklist_versions (
    id_cvr        BIGSERIAL PRIMARY KEY,
    num_cvr       INTEGER   NOT NULL,
    cre_cvr       TIMESTAMP NOT NULL,
    id_usr_cre_fk BIGINT,
    CONSTRAINT uq_checklist_versions_num_cvr UNIQUE (num_cvr),
    CONSTRAINT ck_checklist_versions_num_cvr CHECK (num_cvr > 0),
    CONSTRAINT fk_checklist_versions_id_usr_cre_fk
        FOREIGN KEY (id_usr_cre_fk) REFERENCES users (id_usr)
);

CREATE INDEX idx_checklist_versions_id_usr_cre_fk ON checklist_versions (id_usr_cre_fk);

-- 8. CHECKLIST_CHANGES (cch)
CREATE TABLE checklist_changes (
    id_cch    BIGSERIAL PRIMARY KEY,
    id_cvr_fk BIGINT      NOT NULL,
    id_cit_fk BIGINT      NOT NULL,
    typ_cch   VARCHAR(20) NOT NULL,
    CONSTRAINT uq_checklist_changes_id_cvr_fk_id_cit_fk UNIQUE (id_cvr_fk, id_cit_fk),
    CONSTRAINT ck_checklist_changes_typ_cch CHECK (typ_cch IN ('ADDED', 'MODIFIED', 'REMOVED')),
    CONSTRAINT fk_checklist_changes_id_cvr_fk
        FOREIGN KEY (id_cvr_fk) REFERENCES checklist_versions (id_cvr),
    CONSTRAINT fk_checklist_changes_id_cit_fk
        FOREIGN KEY (id_cit_fk) REFERENCES checklist_items (id_cit)
);

CREATE INDEX idx_checklist_changes_id_cvr_fk ON checklist_changes (id_cvr_fk);
CREATE INDEX idx_checklist_changes_id_cit_fk ON checklist_changes (id_cit_fk);

-- 9. INSPECTIONS (ins)
-- wsd_ins must be the Monday of the week (ISODOW = 1 in PostgreSQL).
-- id_usr_ins_fk references the inspector who opened the weekly sheet.
CREATE TABLE inspections (
    id_ins        BIGSERIAL PRIMARY KEY,
    uui_ins       UUID        NOT NULL,
    wsd_ins       DATE        NOT NULL,
    sta_ins       VARCHAR(20) NOT NULL,
    id_dep_fk     BIGINT      NOT NULL,
    id_veh_fk     BIGINT      NOT NULL,
    id_drv_fk     BIGINT      NOT NULL,
    id_usr_ins_fk BIGINT      NOT NULL,
    id_cvr_fk     BIGINT      NOT NULL,
    CONSTRAINT uq_inspections_uui_ins UNIQUE (uui_ins),
    CONSTRAINT uq_inspections_id_veh_fk_wsd_ins UNIQUE (id_veh_fk, wsd_ins),
    CONSTRAINT ck_inspections_wsd_ins_monday CHECK (EXTRACT(ISODOW FROM wsd_ins) = 1),
    CONSTRAINT ck_inspections_sta_ins CHECK (sta_ins IN ('DRAFT', 'COMPLETED', 'NOT_PERFORMED')),
    CONSTRAINT fk_inspections_id_dep_fk
        FOREIGN KEY (id_dep_fk) REFERENCES departments (id_dep),
    CONSTRAINT fk_inspections_id_veh_fk
        FOREIGN KEY (id_veh_fk) REFERENCES vehicles (id_veh),
    CONSTRAINT fk_inspections_id_drv_fk
        FOREIGN KEY (id_drv_fk) REFERENCES drivers (id_drv),
    CONSTRAINT fk_inspections_id_usr_ins_fk
        FOREIGN KEY (id_usr_ins_fk) REFERENCES users (id_usr),
    CONSTRAINT fk_inspections_id_cvr_fk
        FOREIGN KEY (id_cvr_fk) REFERENCES checklist_versions (id_cvr)
);

CREATE INDEX idx_inspections_id_dep_fk ON inspections (id_dep_fk);
CREATE INDEX idx_inspections_id_veh_fk ON inspections (id_veh_fk);
CREATE INDEX idx_inspections_id_drv_fk ON inspections (id_drv_fk);
CREATE INDEX idx_inspections_id_usr_ins_fk ON inspections (id_usr_ins_fk);
CREATE INDEX idx_inspections_id_cvr_fk ON inspections (id_cvr_fk);

-- 10. INSPECTION_DETAILS (idt)
-- res_idt allows NULL when the item is still pending evaluation.
CREATE TABLE inspection_details (
    id_idt        BIGSERIAL PRIMARY KEY,
    id_ins_fk     BIGINT      NOT NULL,
    id_cit_fk     BIGINT      NOT NULL,
    dat_idt       DATE        NOT NULL,
    res_idt       VARCHAR(10),
    com_idt       VARCHAR(500),
    id_usr_rec_fk BIGINT      NOT NULL,
    CONSTRAINT uq_inspection_details_id_ins_fk_id_cit_fk_dat_idt UNIQUE (id_ins_fk, id_cit_fk, dat_idt),
    CONSTRAINT ck_inspection_details_res_idt CHECK (res_idt IS NULL OR res_idt IN ('GOOD', 'BAD')),
    CONSTRAINT fk_inspection_details_id_ins_fk
        FOREIGN KEY (id_ins_fk) REFERENCES inspections (id_ins),
    CONSTRAINT fk_inspection_details_id_cit_fk
        FOREIGN KEY (id_cit_fk) REFERENCES checklist_items (id_cit),
    CONSTRAINT fk_inspection_details_id_usr_rec_fk
        FOREIGN KEY (id_usr_rec_fk) REFERENCES users (id_usr)
);

CREATE INDEX idx_inspection_details_id_ins_fk ON inspection_details (id_ins_fk);
CREATE INDEX idx_inspection_details_id_cit_fk ON inspection_details (id_cit_fk);
CREATE INDEX idx_inspection_details_id_usr_rec_fk ON inspection_details (id_usr_rec_fk);

-- 11. INCIDENTS (inc)
CREATE TABLE incidents (
    id_inc    BIGSERIAL PRIMARY KEY,
    uui_inc   UUID          NOT NULL,
    id_ins_fk BIGINT        NOT NULL,
    occ_inc   TIMESTAMP     NOT NULL,
    des_inc   VARCHAR(1000) NOT NULL,
    CONSTRAINT uq_incidents_uui_inc UNIQUE (uui_inc),
    CONSTRAINT fk_incidents_id_ins_fk
        FOREIGN KEY (id_ins_fk) REFERENCES inspections (id_ins)
);

CREATE INDEX idx_incidents_id_ins_fk ON incidents (id_ins_fk);

-- 12. INSPECTION_VERSIONS (ivr)
CREATE TABLE inspection_versions (
    id_ivr        BIGSERIAL PRIMARY KEY,
    id_ins_fk     BIGINT       NOT NULL,
    num_ivr       INTEGER      NOT NULL,
    cre_ivr       TIMESTAMP    NOT NULL,
    des_ivr       VARCHAR(500) NOT NULL,
    id_usr_chg_fk BIGINT       NOT NULL,
    CONSTRAINT uq_inspection_versions_id_ins_fk_num_ivr UNIQUE (id_ins_fk, num_ivr),
    CONSTRAINT ck_inspection_versions_num_ivr CHECK (num_ivr > 0),
    CONSTRAINT fk_inspection_versions_id_ins_fk
        FOREIGN KEY (id_ins_fk) REFERENCES inspections (id_ins),
    CONSTRAINT fk_inspection_versions_id_usr_chg_fk
        FOREIGN KEY (id_usr_chg_fk) REFERENCES users (id_usr)
);

CREATE INDEX idx_inspection_versions_id_ins_fk ON inspection_versions (id_ins_fk);
CREATE INDEX idx_inspection_versions_id_usr_chg_fk ON inspection_versions (id_usr_chg_fk);
