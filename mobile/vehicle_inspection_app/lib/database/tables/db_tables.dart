class DbTables {
  DbTables._();

  // Catalogs
  static const String branches = 'branches';
  static const String departments = 'departments';
  static const String vehicles = 'vehicles';
  static const String drivers = 'drivers';
  static const String checklistItems = 'checklist_items';

  // Local work
  static const String inspections = 'inspections';
  static const String inspectionDetails = 'inspection_details';
  static const String incidents = 'incidents';

  // Sync queue (SQLite only)
  static const String syncQueue = 'sync_queue';

  static const List<String> createStatementsV1 = [
    '''
    CREATE TABLE $branches (
      id_bra INTEGER PRIMARY KEY,
      nam_bra TEXT NOT NULL,
      adr_bra TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE $departments (
      id_dep INTEGER PRIMARY KEY,
      nam_dep TEXT NOT NULL,
      mgr_dep TEXT,
      id_bra_fk INTEGER NOT NULL,
      FOREIGN KEY (id_bra_fk) REFERENCES $branches (id_bra)
    )
    ''',
    'CREATE INDEX idx_departments_id_bra_fk ON $departments (id_bra_fk)',
    '''
    CREATE TABLE $vehicles (
      id_veh INTEGER PRIMARY KEY,
      num_veh TEXT NOT NULL UNIQUE,
      plt_veh TEXT NOT NULL UNIQUE,
      mod_veh TEXT NOT NULL,
      chs_veh TEXT NOT NULL,
      col_veh TEXT NOT NULL,
      yea_veh INTEGER NOT NULL,
      sta_veh TEXT NOT NULL CHECK (sta_veh IN ('ACTIVE', 'INACTIVE')),
      reg_veh TEXT NOT NULL,
      eng_veh TEXT NOT NULL,
      cap_veh INTEGER NOT NULL CHECK (cap_veh > 0)
    )
    ''',
    '''
    CREATE TABLE $drivers (
      id_drv INTEGER PRIMARY KEY,
      nid_drv TEXT NOT NULL UNIQUE,
      fnm_drv TEXT NOT NULL,
      mnm_drv TEXT,
      lnm_drv TEXT NOT NULL,
      slm_drv TEXT,
      lic_drv TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE $checklistItems (
      id_cit INTEGER PRIMARY KEY,
      num_cit INTEGER NOT NULL CHECK (num_cit > 0),
      des_cit TEXT NOT NULL,
      sta_cit TEXT NOT NULL CHECK (sta_cit IN ('ACTIVE', 'INACTIVE'))
    )
    ''',
    '''
    CREATE TABLE $inspections (
      uui_ins TEXT PRIMARY KEY,
      id_ins INTEGER UNIQUE,
      wsd_ins TEXT NOT NULL,
      sta_ins TEXT NOT NULL CHECK (sta_ins IN ('DRAFT', 'COMPLETED', 'NOT_PERFORMED')),
      id_dep_fk INTEGER NOT NULL,
      id_veh_fk INTEGER NOT NULL,
      id_drv_fk INTEGER NOT NULL,
      id_usr_ins_fk INTEGER NOT NULL,
      id_cvr_fk INTEGER NOT NULL,
      ver_ins INTEGER NOT NULL DEFAULT 0 CHECK (ver_ins >= 0),
      UNIQUE (id_veh_fk, wsd_ins),
      FOREIGN KEY (id_dep_fk) REFERENCES $departments (id_dep),
      FOREIGN KEY (id_veh_fk) REFERENCES $vehicles (id_veh),
      FOREIGN KEY (id_drv_fk) REFERENCES $drivers (id_drv)
    )
    ''',
    'CREATE INDEX idx_inspections_id_veh_fk ON $inspections (id_veh_fk)',
    'CREATE INDEX idx_inspections_id_dep_fk ON $inspections (id_dep_fk)',
    'CREATE INDEX idx_inspections_id_drv_fk ON $inspections (id_drv_fk)',
    '''
    CREATE TABLE $inspectionDetails (
      id_idt INTEGER PRIMARY KEY AUTOINCREMENT,
      uui_ins_fk TEXT NOT NULL,
      id_ins_fk INTEGER,
      id_cit_fk INTEGER NOT NULL,
      dat_idt TEXT NOT NULL,
      res_idt TEXT CHECK (res_idt IS NULL OR res_idt IN ('GOOD', 'BAD')),
      com_idt TEXT,
      id_usr_rec_fk INTEGER NOT NULL,
      UNIQUE (uui_ins_fk, id_cit_fk, dat_idt),
      FOREIGN KEY (uui_ins_fk) REFERENCES $inspections (uui_ins),
      FOREIGN KEY (id_cit_fk) REFERENCES $checklistItems (id_cit)
    )
    ''',
    'CREATE INDEX idx_inspection_details_uui_ins_fk ON $inspectionDetails (uui_ins_fk)',
    'CREATE INDEX idx_inspection_details_id_cit_fk ON $inspectionDetails (id_cit_fk)',
    '''
    CREATE TABLE $incidents (
      uui_inc TEXT PRIMARY KEY,
      id_inc INTEGER UNIQUE,
      uui_ins_fk TEXT NOT NULL,
      id_ins_fk INTEGER,
      occ_inc TEXT NOT NULL,
      des_inc TEXT NOT NULL,
      FOREIGN KEY (uui_ins_fk) REFERENCES $inspections (uui_ins)
    )
    ''',
    'CREATE INDEX idx_incidents_uui_ins_fk ON $incidents (uui_ins_fk)',
    '''
    CREATE TABLE $syncQueue (
      id_syq INTEGER PRIMARY KEY AUTOINCREMENT,
      ent_syq TEXT NOT NULL,
      uui_syq TEXT NOT NULL,
      opr_syq TEXT NOT NULL,
      pay_syq TEXT NOT NULL,
      sta_syq TEXT NOT NULL DEFAULT 'PENDING'
        CHECK (sta_syq IN ('PENDING', 'SENT', 'CONFLICT', 'ERROR')),
      ret_syq INTEGER NOT NULL DEFAULT 0 CHECK (ret_syq >= 0),
      err_syq TEXT,
      cre_syq TEXT NOT NULL,
      upd_syq TEXT NOT NULL
    )
    ''',
    'CREATE INDEX idx_sync_queue_sta_syq_cre_syq ON $syncQueue (sta_syq, cre_syq)',
    'CREATE INDEX idx_sync_queue_ent_syq_uui_syq ON $syncQueue (ent_syq, uui_syq)',
  ];
}
