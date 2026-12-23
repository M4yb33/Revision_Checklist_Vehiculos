-- ==============================================================================
-- V1: Esquema base del sistema de checklist de revision de vehiculos
-- Orden de creacion segun dependencias referenciales (sin ON DELETE CASCADE)
-- ==============================================================================

-- 1. SUCURSAL
CREATE TABLE sucursal (
    id_suc  BIGSERIAL PRIMARY KEY,
    nom_suc VARCHAR(100) NOT NULL,
    dir_suc VARCHAR(200) NOT NULL
);

-- 2. DEPARTAMENTO
CREATE TABLE departamento (
    id_dep     BIGSERIAL PRIMARY KEY,
    nom_dep    VARCHAR(100) NOT NULL,
    jef_dep    VARCHAR(120),
    id_suc_per BIGINT NOT NULL,
    CONSTRAINT fk_departamento_sucursal
        FOREIGN KEY (id_suc_per) REFERENCES sucursal (id_suc)
);

CREATE INDEX idx_departamento_id_suc_per ON departamento (id_suc_per);

-- 3. VEHICULOS
CREATE TABLE vehiculos (
    id_veh      BIGSERIAL PRIMARY KEY,
    num_veh     VARCHAR(30)  NOT NULL,
    pla_veh     VARCHAR(20)  NOT NULL,
    mod_veh     VARCHAR(100) NOT NULL,
    cha_veh     VARCHAR(50)  NOT NULL,
    col_veh     VARCHAR(40)  NOT NULL,
    anio_veh    INTEGER      NOT NULL,
    est_veh     VARCHAR(20)  NOT NULL,
    fec_reg_veh DATE         NOT NULL,
    mot_veh     VARCHAR(50)  NOT NULL,
    cap_pas_veh INTEGER      NOT NULL,
    CONSTRAINT uq_vehiculos_num_veh UNIQUE (num_veh),
    CONSTRAINT uq_vehiculos_pla_veh UNIQUE (pla_veh),
    CONSTRAINT ck_vehiculos_est_veh CHECK (est_veh IN ('ACTIVO', 'INACTIVO')),
    CONSTRAINT ck_vehiculos_cap_pas_veh CHECK (cap_pas_veh > 0)
);

-- 4. CONDUCTOR
CREATE TABLE conductor (
    id_con   BIGSERIAL PRIMARY KEY,
    ced_con  VARCHAR(20) NOT NULL,
    nom1_con VARCHAR(50) NOT NULL,
    nom2_con VARCHAR(50),
    ape1_con VARCHAR(50) NOT NULL,
    ape2_con VARCHAR(50),
    lic_con  VARCHAR(30) NOT NULL,
    CONSTRAINT uq_conductor_ced_con UNIQUE (ced_con)
);

-- 5. USUARIO
CREATE TABLE usuario (
    id_usu         BIGSERIAL PRIMARY KEY,
    ced_usu        VARCHAR(20)  NOT NULL,
    nom1_usu       VARCHAR(50)  NOT NULL,
    nom2_usu       VARCHAR(50),
    ape1_usu       VARCHAR(50)  NOT NULL,
    ape2_usu       VARCHAR(50),
    cel_usu        VARCHAR(20),
    cor_usu        VARCHAR(120) NOT NULL,
    login_usu      VARCHAR(50)  NOT NULL,
    clave_hash_usu VARCHAR(100) NOT NULL,
    rol_usu        VARCHAR(20)  NOT NULL,
    est_usu        VARCHAR(20)  NOT NULL,
    CONSTRAINT uq_usuario_ced_usu UNIQUE (ced_usu),
    CONSTRAINT uq_usuario_login_usu UNIQUE (login_usu),
    CONSTRAINT ck_usuario_rol_usu CHECK (rol_usu IN ('REVISOR')),
    CONSTRAINT ck_usuario_est_usu CHECK (est_usu IN ('ACTIVO', 'INACTIVO'))
);

-- 6. ITEM_REVISION
CREATE TABLE item_revision (
    id_ite_rev  BIGSERIAL PRIMARY KEY,
    num_ite_rev INTEGER      NOT NULL,
    det_ite_rev VARCHAR(200) NOT NULL,
    est_ite_rev VARCHAR(20)  NOT NULL,
    CONSTRAINT ck_item_revision_num_ite_rev CHECK (num_ite_rev > 0),
    CONSTRAINT ck_item_revision_est_ite_rev CHECK (est_ite_rev IN ('ACTIVO', 'INACTIVO'))
);

-- 7. VERSION_CHECKLIST
-- id_usu_per admite NULL para la carga inicial de la version 1 del checklist.
CREATE TABLE version_checklist (
    id_ver     BIGSERIAL PRIMARY KEY,
    num_ver    INTEGER   NOT NULL,
    fec_ver    TIMESTAMP NOT NULL,
    id_usu_per BIGINT,
    CONSTRAINT uq_version_checklist_num_ver UNIQUE (num_ver),
    CONSTRAINT ck_version_checklist_num_ver CHECK (num_ver > 0),
    CONSTRAINT fk_version_checklist_usuario
        FOREIGN KEY (id_usu_per) REFERENCES usuario (id_usu)
);

CREATE INDEX idx_version_checklist_id_usu_per ON version_checklist (id_usu_per);

-- 8. CAMBIO_CHECKLIST
CREATE TABLE cambio_checklist (
    id_cam         BIGSERIAL PRIMARY KEY,
    id_ver_per     BIGINT      NOT NULL,
    id_ite_rev_per BIGINT      NOT NULL,
    tipo_cambio    VARCHAR(20) NOT NULL,
    CONSTRAINT uq_cambio_checklist_ver_ite UNIQUE (id_ver_per, id_ite_rev_per),
    CONSTRAINT ck_cambio_checklist_tipo_cambio CHECK (tipo_cambio IN ('AGREGADO', 'MODIFICADO', 'ELIMINADO')),
    CONSTRAINT fk_cambio_checklist_version
        FOREIGN KEY (id_ver_per) REFERENCES version_checklist (id_ver),
    CONSTRAINT fk_cambio_checklist_item
        FOREIGN KEY (id_ite_rev_per) REFERENCES item_revision (id_ite_rev)
);

CREATE INDEX idx_cambio_checklist_id_ver_per ON cambio_checklist (id_ver_per);
CREATE INDEX idx_cambio_checklist_id_ite_rev_per ON cambio_checklist (id_ite_rev_per);

-- 9. REVISION
-- fec_ini_rev debe corresponder al lunes de la semana (ISODOW = 1 en PostgreSQL).
-- id_rev_per referencia al usuario revisor que abrio la hoja.
CREATE TABLE revision (
    cod_rev     BIGSERIAL PRIMARY KEY,
    uuid_rev    UUID        NOT NULL,
    fec_ini_rev DATE        NOT NULL,
    est_rev     VARCHAR(20) NOT NULL,
    id_dep_per  BIGINT      NOT NULL,
    id_veh_per  BIGINT      NOT NULL,
    id_con_per  BIGINT      NOT NULL,
    id_rev_per  BIGINT      NOT NULL,
    id_ver_per  BIGINT      NOT NULL,
    CONSTRAINT uq_revision_uuid_rev UNIQUE (uuid_rev),
    CONSTRAINT uq_revision_veh_fec_ini UNIQUE (id_veh_per, fec_ini_rev),
    CONSTRAINT ck_revision_fec_ini_lunes CHECK (EXTRACT(ISODOW FROM fec_ini_rev) = 1),
    CONSTRAINT ck_revision_est_rev CHECK (est_rev IN ('BORRADOR', 'FINALIZADA', 'NO_REALIZADA')),
    CONSTRAINT fk_revision_departamento
        FOREIGN KEY (id_dep_per) REFERENCES departamento (id_dep),
    CONSTRAINT fk_revision_vehiculo
        FOREIGN KEY (id_veh_per) REFERENCES vehiculos (id_veh),
    CONSTRAINT fk_revision_conductor
        FOREIGN KEY (id_con_per) REFERENCES conductor (id_con),
    CONSTRAINT fk_revision_revisor
        FOREIGN KEY (id_rev_per) REFERENCES usuario (id_usu),
    CONSTRAINT fk_revision_version_checklist
        FOREIGN KEY (id_ver_per) REFERENCES version_checklist (id_ver)
);

CREATE INDEX idx_revision_id_dep_per ON revision (id_dep_per);
CREATE INDEX idx_revision_id_veh_per ON revision (id_veh_per);
CREATE INDEX idx_revision_id_con_per ON revision (id_con_per);
CREATE INDEX idx_revision_id_rev_per ON revision (id_rev_per);
CREATE INDEX idx_revision_id_ver_per ON revision (id_ver_per);

-- 10. DETALLE_REVISION
-- res_det_rev admite NULL cuando el item esta pendiente de revision.
CREATE TABLE detalle_revision (
    id_det_rev     BIGSERIAL PRIMARY KEY,
    cod_rev_per    BIGINT      NOT NULL,
    id_ite_rev_per BIGINT      NOT NULL,
    fec_det_rev    DATE        NOT NULL,
    res_det_rev    VARCHAR(10),
    com_det        VARCHAR(500),
    id_usu_per     BIGINT      NOT NULL,
    CONSTRAINT uq_detalle_revision_rev_ite_fec UNIQUE (cod_rev_per, id_ite_rev_per, fec_det_rev),
    CONSTRAINT ck_detalle_revision_res_det_rev CHECK (res_det_rev IS NULL OR res_det_rev IN ('BIEN', 'MAL')),
    CONSTRAINT fk_detalle_revision_revision
        FOREIGN KEY (cod_rev_per) REFERENCES revision (cod_rev),
    CONSTRAINT fk_detalle_revision_item
        FOREIGN KEY (id_ite_rev_per) REFERENCES item_revision (id_ite_rev),
    CONSTRAINT fk_detalle_revision_usuario
        FOREIGN KEY (id_usu_per) REFERENCES usuario (id_usu)
);

CREATE INDEX idx_detalle_revision_cod_rev_per ON detalle_revision (cod_rev_per);
CREATE INDEX idx_detalle_revision_id_ite_rev_per ON detalle_revision (id_ite_rev_per);
CREATE INDEX idx_detalle_revision_id_usu_per ON detalle_revision (id_usu_per);

-- 11. NOVEDAD
CREATE TABLE novedad (
    id_nov      BIGSERIAL PRIMARY KEY,
    uuid_nov    UUID          NOT NULL,
    cod_rev_per BIGINT        NOT NULL,
    fec_nov     TIMESTAMP     NOT NULL,
    des_nov     VARCHAR(1000) NOT NULL,
    CONSTRAINT uq_novedad_uuid_nov UNIQUE (uuid_nov),
    CONSTRAINT fk_novedad_revision
        FOREIGN KEY (cod_rev_per) REFERENCES revision (cod_rev)
);

CREATE INDEX idx_novedad_cod_rev_per ON novedad (cod_rev_per);

-- 12. VERSION_REVISION
CREATE TABLE version_revision (
    id_vrs      BIGSERIAL PRIMARY KEY,
    cod_rev_per BIGINT       NOT NULL,
    num_vrs     INTEGER      NOT NULL,
    fec_vrs     TIMESTAMP    NOT NULL,
    des_cam_vrs VARCHAR(500) NOT NULL,
    id_usu_per  BIGINT       NOT NULL,
    CONSTRAINT uq_version_revision_cod_num UNIQUE (cod_rev_per, num_vrs),
    CONSTRAINT ck_version_revision_num_vrs CHECK (num_vrs > 0),
    CONSTRAINT fk_version_revision_revision
        FOREIGN KEY (cod_rev_per) REFERENCES revision (cod_rev),
    CONSTRAINT fk_version_revision_usuario
        FOREIGN KEY (id_usu_per) REFERENCES usuario (id_usu)
);

CREATE INDEX idx_version_revision_cod_rev_per ON version_revision (cod_rev_per);
CREATE INDEX idx_version_revision_id_usu_per ON version_revision (id_usu_per);
