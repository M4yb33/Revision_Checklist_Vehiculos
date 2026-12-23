-- ==============================================================================
-- V2: Carga inicial de los 19 items del formulario y version 1 del checklist
-- Se ejecuta en todos los entornos (incluido produccion).
-- ==============================================================================

INSERT INTO item_revision (num_ite_rev, det_ite_rev, est_ite_rev) VALUES
    (1,  'Limpieza y lavado de la unidad',                    'ACTIVO'),
    (2,  'Nivel del líquido refrigerante',                    'ACTIVO'),
    (3,  'Nivel de agua del sistema de limpiaparabrisas',     'ACTIVO'),
    (4,  'Nivel de líquido de frenos',                        'ACTIVO'),
    (5,  'Nivel de aceite del motor',                         'ACTIVO'),
    (6,  'Temperatura de funcionamiento del motor',           'ACTIVO'),
    (7,  'Nivel de aceite hidráulico de la dirección',        'ACTIVO'),
    (8,  'Nivel del líquido del embrague',                    'ACTIVO'),
    (9,  'Instalaciones eléctricas',                          'ACTIVO'),
    (10, 'Batería (nivel de electrolito)',                    'ACTIVO'),
    (11, 'Estado de neumáticos (presión - labrado)',          'ACTIVO'),
    (12, 'Cinturones de seguridad',                           'ACTIVO'),
    (13, 'Luces exteriores',                                  'ACTIVO'),
    (14, 'Luces interiores',                                  'ACTIVO'),
    (15, 'Retrovisores',                                      'ACTIVO'),
    (16, 'Pito',                                              'ACTIVO'),
    (17, 'Herramientas básicas (playo, destornilladores)',    'ACTIVO'),
    (18, 'Extintor de incendios',                             'ACTIVO'),
    (19, 'Fugas de aceite y combustible',                     'ACTIVO');

INSERT INTO version_checklist (num_ver, fec_ver, id_usu_per)
VALUES (1, CURRENT_TIMESTAMP, NULL);

INSERT INTO cambio_checklist (id_ver_per, id_ite_rev_per, tipo_cambio)
SELECT vc.id_ver, ir.id_ite_rev, 'AGREGADO'
FROM version_checklist vc
CROSS JOIN item_revision ir
WHERE vc.num_ver = 1;
