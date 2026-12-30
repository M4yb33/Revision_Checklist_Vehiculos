-- ==============================================================================
-- R__dev_seed_data: Fictitious seed data (dev profile only)
-- Repeatable and idempotent script: never assigns IDs manually or duplicates rows.
-- ==============================================================================

-- 1. Test INSPECTOR users (fictitious valid Ecuadorian cedulas + BCrypt hashes)
-- Explicitly set mcp_usr because V4 defined DEFAULT FALSE (a coordinated migration after B2's V5
-- will switch the column default to TRUE for direct SQL provisioning).
-- 0100000017: ready for standard dev login (mcp_usr = FALSE).
-- 0100000025: temporary password requiring mandatory change on first login (mcp_usr = TRUE).
-- ON CONFLICT DO NOTHING ensures existing accounts are never overwritten.
INSERT INTO users (
    nid_usr, fnm_usr, mnm_usr, lnm_usr, slm_usr,
    phn_usr, eml_usr, unm_usr, pwd_usr, rol_usr, sta_usr, mcp_usr
) VALUES
    (
        '0100000017', 'Carlos', 'Andres', 'Mendoza', 'Paredes',
        '0991112233', 'inspector1@empresa.local', NULL,
        '$2a$10$y81.bt7ohHQ5NVjZ8Rruve7CZsZQUiHnQIDYmU5ZIJLd8fN32OYSq',
        'INSPECTOR', 'ACTIVE', FALSE
    ),
    (
        '0100000025', 'Maria', 'Fernanda', 'Salazar', 'Vera',
        '0994445566', 'inspector2@empresa.local', NULL,
        '$2a$10$0NhD/U3yY9KRvXYsTZO7qe/GZtKlDQojYuyYnu1mzMNus9tTPnxUq',
        'INSPECTOR', 'ACTIVE', TRUE
    )
ON CONFLICT (nid_usr) DO NOTHING;

-- 2. Fictitious branches
INSERT INTO branches (nam_bra, adr_bra)
SELECT v.nam_bra, v.adr_bra
FROM (VALUES
    ('Sucursal Matriz Quito', 'Av. Amazonas N34-120 y Naciones Unidas'),
    ('Sucursal Guayaquil Norte', 'Av. Francisco de Orellana Km 4.5')
) AS v(nam_bra, adr_bra)
WHERE NOT EXISTS (
    SELECT 1 FROM branches b WHERE b.nam_bra = v.nam_bra
);

-- 3. Fictitious departments (linked by branch name, no manual IDs)
INSERT INTO departments (nam_dep, mgr_dep, id_bra_fk)
SELECT v.nam_dep, v.mgr_dep, b.id_bra
FROM (VALUES
    ('Logistica y Transporte', 'Ing. Roberto Cevallos', 'Sucursal Matriz Quito'),
    ('Mantenimiento de Flota', 'Ing. Lorena Andrade',   'Sucursal Matriz Quito'),
    ('Operaciones Costa',      'Ing. Diego Benitez',    'Sucursal Guayaquil Norte')
) AS v(nam_dep, mgr_dep, branch_name)
JOIN branches b ON b.nam_bra = v.branch_name
WHERE NOT EXISTS (
    SELECT 1
    FROM departments d
    WHERE d.nam_dep = v.nam_dep
      AND d.id_bra_fk = b.id_bra
);

-- 4. Fictitious vehicles
INSERT INTO vehicles (
    num_veh, plt_veh, mod_veh, chs_veh, col_veh,
    yea_veh, sta_veh, reg_veh, eng_veh, cap_veh
) VALUES
    ('VEH-001', 'PBA-1234', 'Toyota Hilux 4x4',  'CHS-THX-20230001', 'Blanco', 2023, 'ACTIVE',   DATE '2024-01-15', 'MOT-2GD-900101', 5),
    ('VEH-002', 'PBC-5678', 'Chevrolet D-Max',   'CHS-CDM-20220002', 'Gris',   2022, 'ACTIVE',   DATE '2023-06-20', 'MOT-4JJ-900202', 5),
    ('VEH-003', 'GSA-9012', 'Hyundai H1 Panel',  'CHS-HYH-20210003', 'Plata',  2021, 'INACTIVE', DATE '2022-03-10', 'MOT-D4C-900303', 3)
ON CONFLICT (num_veh) DO NOTHING;

-- 5. Fictitious drivers
INSERT INTO drivers (
    nid_drv, fnm_drv, mnm_drv, lnm_drv, slm_drv, lic_drv
) VALUES
    ('1711223344', 'Jorge', 'Luis',    'Paredes', 'Gomez',   'LIC-C-171122'),
    ('1722334455', 'Ana',   NULL,      'Morales', 'Castillo','LIC-B-172233'),
    ('0912345678', 'Pedro', 'Esteban', 'Ramos',   NULL,      'LIC-E-091234')
ON CONFLICT (nid_drv) DO NOTHING;
