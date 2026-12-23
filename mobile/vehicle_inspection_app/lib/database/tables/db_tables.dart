class DbTables {
  DbTables._();

  // Catalogos
  static const String sucursal = 'sucursal';
  static const String departamento = 'departamento';
  static const String vehiculos = 'vehiculos';
  static const String conductor = 'conductor';
  static const String itemRevision = 'item_revision';

  // Trabajo local
  static const String revision = 'revision';
  static const String detalleRevision = 'detalle_revision';
  static const String novedad = 'novedad';

  // Cola de sincronizacion (exclusiva de SQLite)
  static const String syncQueue = 'sync_queue';

  static const List<String> createStatementsV1 = [
    '''
    CREATE TABLE $sucursal (
      id_suc INTEGER PRIMARY KEY,
      nom_suc TEXT NOT NULL,
      dir_suc TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE $departamento (
      id_dep INTEGER PRIMARY KEY,
      nom_dep TEXT NOT NULL,
      jef_dep TEXT,
      id_suc_per INTEGER NOT NULL,
      FOREIGN KEY (id_suc_per) REFERENCES $sucursal (id_suc)
    )
    ''',
    'CREATE INDEX idx_departamento_id_suc_per ON $departamento (id_suc_per)',
    '''
    CREATE TABLE $vehiculos (
      id_veh INTEGER PRIMARY KEY,
      num_veh TEXT NOT NULL UNIQUE,
      pla_veh TEXT NOT NULL UNIQUE,
      mod_veh TEXT NOT NULL,
      cha_veh TEXT NOT NULL,
      col_veh TEXT NOT NULL,
      anio_veh INTEGER NOT NULL,
      est_veh TEXT NOT NULL CHECK (est_veh IN ('ACTIVO', 'INACTIVO')),
      fec_reg_veh TEXT NOT NULL,
      mot_veh TEXT NOT NULL,
      cap_pas_veh INTEGER NOT NULL CHECK (cap_pas_veh > 0)
    )
    ''',
    '''
    CREATE TABLE $conductor (
      id_con INTEGER PRIMARY KEY,
      ced_con TEXT NOT NULL UNIQUE,
      nom1_con TEXT NOT NULL,
      nom2_con TEXT,
      ape1_con TEXT NOT NULL,
      ape2_con TEXT,
      lic_con TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE $itemRevision (
      id_ite_rev INTEGER PRIMARY KEY,
      num_ite_rev INTEGER NOT NULL CHECK (num_ite_rev > 0),
      det_ite_rev TEXT NOT NULL,
      est_ite_rev TEXT NOT NULL CHECK (est_ite_rev IN ('ACTIVO', 'INACTIVO'))
    )
    ''',
    '''
    CREATE TABLE $revision (
      uuid_rev TEXT PRIMARY KEY,
      cod_rev INTEGER UNIQUE,
      fec_ini_rev TEXT NOT NULL,
      est_rev TEXT NOT NULL CHECK (est_rev IN ('BORRADOR', 'FINALIZADA', 'NO_REALIZADA')),
      id_dep_per INTEGER NOT NULL,
      id_veh_per INTEGER NOT NULL,
      id_con_per INTEGER NOT NULL,
      id_rev_per INTEGER NOT NULL,
      id_ver_per INTEGER NOT NULL,
      num_vrs INTEGER NOT NULL DEFAULT 0 CHECK (num_vrs >= 0),
      UNIQUE (id_veh_per, fec_ini_rev),
      FOREIGN KEY (id_dep_per) REFERENCES $departamento (id_dep),
      FOREIGN KEY (id_veh_per) REFERENCES $vehiculos (id_veh),
      FOREIGN KEY (id_con_per) REFERENCES $conductor (id_con)
    )
    ''',
    'CREATE INDEX idx_revision_id_veh_per ON $revision (id_veh_per)',
    'CREATE INDEX idx_revision_id_dep_per ON $revision (id_dep_per)',
    'CREATE INDEX idx_revision_id_con_per ON $revision (id_con_per)',
    '''
    CREATE TABLE $detalleRevision (
      id_det_rev INTEGER PRIMARY KEY AUTOINCREMENT,
      uuid_rev_per TEXT NOT NULL,
      cod_rev_per INTEGER,
      id_ite_rev_per INTEGER NOT NULL,
      fec_det_rev TEXT NOT NULL,
      res_det_rev TEXT CHECK (res_det_rev IS NULL OR res_det_rev IN ('BIEN', 'MAL')),
      com_det TEXT,
      id_usu_per INTEGER NOT NULL,
      UNIQUE (uuid_rev_per, id_ite_rev_per, fec_det_rev),
      FOREIGN KEY (uuid_rev_per) REFERENCES $revision (uuid_rev),
      FOREIGN KEY (id_ite_rev_per) REFERENCES $itemRevision (id_ite_rev)
    )
    ''',
    'CREATE INDEX idx_detalle_revision_uuid_rev_per ON $detalleRevision (uuid_rev_per)',
    'CREATE INDEX idx_detalle_revision_id_ite_rev_per ON $detalleRevision (id_ite_rev_per)',
    '''
    CREATE TABLE $novedad (
      uuid_nov TEXT PRIMARY KEY,
      id_nov INTEGER UNIQUE,
      uuid_rev_per TEXT NOT NULL,
      cod_rev_per INTEGER,
      fec_nov TEXT NOT NULL,
      des_nov TEXT NOT NULL,
      FOREIGN KEY (uuid_rev_per) REFERENCES $revision (uuid_rev)
    )
    ''',
    'CREATE INDEX idx_novedad_uuid_rev_per ON $novedad (uuid_rev_per)',
    '''
    CREATE TABLE $syncQueue (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      entity_type TEXT NOT NULL,
      entity_uuid TEXT NOT NULL,
      operation TEXT NOT NULL,
      payload TEXT NOT NULL,
      status TEXT NOT NULL DEFAULT 'PENDIENTE'
        CHECK (status IN ('PENDIENTE', 'ENVIADO', 'CONFLICTO', 'ERROR')),
      retry_count INTEGER NOT NULL DEFAULT 0 CHECK (retry_count >= 0),
      last_error TEXT,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )
    ''',
    'CREATE INDEX idx_sync_queue_status_created ON $syncQueue (status, created_at)',
    'CREATE INDEX idx_sync_queue_entity ON $syncQueue (entity_type, entity_uuid)',
  ];
}
