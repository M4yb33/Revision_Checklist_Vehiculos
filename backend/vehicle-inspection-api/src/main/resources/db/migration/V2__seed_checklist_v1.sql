-- ==============================================================================
-- V2: Initial seed of the 19 checklist items (in Spanish) and checklist version 1
-- Runs in all environments (including production).
-- ==============================================================================

INSERT INTO checklist_items (num_cit, des_cit, sta_cit) VALUES
    (1,  'Limpieza y lavado de la unidad',                    'ACTIVE'),
    (2,  'Nivel del líquido refrigerante',                    'ACTIVE'),
    (3,  'Nivel de agua del sistema de limpiaparabrisas',     'ACTIVE'),
    (4,  'Nivel de líquido de frenos',                        'ACTIVE'),
    (5,  'Nivel de aceite del motor',                         'ACTIVE'),
    (6,  'Temperatura de funcionamiento del motor',           'ACTIVE'),
    (7,  'Nivel de aceite hidráulico de la dirección',        'ACTIVE'),
    (8,  'Nivel del líquido del embrague',                    'ACTIVE'),
    (9,  'Instalaciones eléctricas',                          'ACTIVE'),
    (10, 'Batería (nivel de electrolito)',                    'ACTIVE'),
    (11, 'Estado de neumáticos (presión - labrado)',          'ACTIVE'),
    (12, 'Cinturones de seguridad',                           'ACTIVE'),
    (13, 'Luces exteriores',                                  'ACTIVE'),
    (14, 'Luces interiores',                                  'ACTIVE'),
    (15, 'Retrovisores',                                      'ACTIVE'),
    (16, 'Pito',                                              'ACTIVE'),
    (17, 'Herramientas básicas (playo, destornilladores)',    'ACTIVE'),
    (18, 'Extintor de incendios',                             'ACTIVE'),
    (19, 'Fugas de aceite y combustible',                     'ACTIVE');

INSERT INTO checklist_versions (num_cvr, cre_cvr, id_usr_cre_fk)
VALUES (1, CURRENT_TIMESTAMP, NULL);

INSERT INTO checklist_changes (id_cvr_fk, id_cit_fk, typ_cch)
SELECT cv.id_cvr, ci.id_cit, 'ADDED'
FROM checklist_versions cv
CROSS JOIN checklist_items ci
WHERE cv.num_cvr = 1;
