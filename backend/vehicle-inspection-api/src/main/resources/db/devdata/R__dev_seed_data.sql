-- ==============================================================================
-- R__dev_seed_data: Datos de prueba ficticios (solo perfil dev)
-- Script repetible e idempotente: no asigna IDs manualmente ni duplica filas.
-- ==============================================================================

-- 1. Usuarios REVISOR de prueba (claves hasheadas con BCrypt; ver README para uso local en dev)
INSERT INTO usuario (
    ced_usu, nom1_usu, nom2_usu, ape1_usu, ape2_usu,
    cel_usu, cor_usu, login_usu, clave_hash_usu, rol_usu, est_usu
) VALUES
    (
        '0102030405', 'Carlos', 'Andres', 'Mendoza', 'Paredes',
        '0991112233', 'revisor1@empresa.local', 'revisor1',
        '$2a$10$y81.bt7ohHQ5NVjZ8Rruve7CZsZQUiHnQIDYmU5ZIJLd8fN32OYSq',
        'REVISOR', 'ACTIVO'
    ),
    (
        '0102030406', 'Maria', 'Fernanda', 'Salazar', 'Vera',
        '0994445566', 'revisor2@empresa.local', 'revisor2',
        '$2a$10$0NhD/U3yY9KRvXYsTZO7qe/GZtKlDQojYuyYnu1mzMNus9tTPnxUq',
        'REVISOR', 'ACTIVO'
    )
ON CONFLICT (login_usu) DO NOTHING;

-- 2. Sucursales ficticias
INSERT INTO sucursal (nom_suc, dir_suc)
SELECT v.nom_suc, v.dir_suc
FROM (VALUES
    ('Sucursal Matriz Quito', 'Av. Amazonas N34-120 y Naciones Unidas'),
    ('Sucursal Guayaquil Norte', 'Av. Francisco de Orellana Km 4.5')
) AS v(nom_suc, dir_suc)
WHERE NOT EXISTS (
    SELECT 1 FROM sucursal s WHERE s.nom_suc = v.nom_suc
);

-- 3. Departamentos ficticios (enlazados por nombre de sucursal, sin IDs manuales)
INSERT INTO departamento (nom_dep, jef_dep, id_suc_per)
SELECT v.nom_dep, v.jef_dep, s.id_suc
FROM (VALUES
    ('Logistica y Transporte', 'Ing. Roberto Cevallos', 'Sucursal Matriz Quito'),
    ('Mantenimiento de Flota', 'Ing. Lorena Andrade',   'Sucursal Matriz Quito'),
    ('Operaciones Costa',      'Ing. Diego Benitez',    'Sucursal Guayaquil Norte')
) AS v(nom_dep, jef_dep, nom_suc)
JOIN sucursal s ON s.nom_suc = v.nom_suc
WHERE NOT EXISTS (
    SELECT 1
    FROM departamento d
    WHERE d.nom_dep = v.nom_dep
      AND d.id_suc_per = s.id_suc
);

-- 4. Vehiculos ficticios
INSERT INTO vehiculos (
    num_veh, pla_veh, mod_veh, cha_veh, col_veh,
    anio_veh, est_veh, fec_reg_veh, mot_veh, cap_pas_veh
) VALUES
    ('VEH-001', 'PBA-1234', 'Toyota Hilux 4x4',  'CHS-THX-20230001', 'Blanco', 2023, 'ACTIVO',   DATE '2024-01-15', 'MOT-2GD-900101', 5),
    ('VEH-002', 'PBC-5678', 'Chevrolet D-Max',   'CHS-CDM-20220002', 'Gris',   2022, 'ACTIVO',   DATE '2023-06-20', 'MOT-4JJ-900202', 5),
    ('VEH-003', 'GSA-9012', 'Hyundai H1 Panel',  'CHS-HYH-20210003', 'Plata',  2021, 'INACTIVO', DATE '2022-03-10', 'MOT-D4C-900303', 3)
ON CONFLICT (num_veh) DO NOTHING;

-- 5. Conductores ficticios
INSERT INTO conductor (
    ced_con, nom1_con, nom2_con, ape1_con, ape2_con, lic_con
) VALUES
    ('1711223344', 'Jorge', 'Luis',    'Paredes', 'Gomez',   'LIC-C-171122'),
    ('1722334455', 'Ana',   NULL,      'Morales', 'Castillo','LIC-B-172233'),
    ('0912345678', 'Pedro', 'Esteban', 'Ramos',   NULL,      'LIC-E-091234')
ON CONFLICT (ced_con) DO NOTHING;
