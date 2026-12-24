import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:vehicle_inspection_app/core/sync/sync_queue_item.dart';
import 'package:vehicle_inspection_app/core/sync/sync_status.dart';
import 'package:vehicle_inspection_app/database/app_database.dart';
import 'package:vehicle_inspection_app/database/daos/sync_queue_dao.dart';
import 'package:vehicle_inspection_app/database/tables/db_tables.dart';

void main() {
  sqfliteFfiInit();

  late AppDatabase appDatabase;
  late Database db;

  setUp(() async {
    appDatabase = AppDatabase(
      factory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    db = await appDatabase.database;
  });

  tearDown(() async {
    await appDatabase.close();
  });

  test('creates all required SQLite tables without storing passwords', () async {
    final tablesResult = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'",
    );
    final tableNames = tablesResult.map((row) => row['name']! as String).toSet();

    expect(
      tableNames,
      containsAll({
        DbTables.branches,
        DbTables.departments,
        DbTables.vehicles,
        DbTables.drivers,
        DbTables.checklistItems,
        DbTables.inspections,
        DbTables.inspectionDetails,
        DbTables.incidents,
        DbTables.syncQueue,
      }),
    );
    expect(tableNames, isNot(contains('users')));
  });

  test('stores local inspection with uui_ins, null id_ins, and ver_ins', () async {
    await db.insert(DbTables.branches, {
      'id_bra': 1,
      'nam_bra': 'Sucursal Matriz',
      'adr_bra': 'Av. Principal 100',
    });
    await db.insert(DbTables.departments, {
      'id_dep': 1,
      'nam_dep': 'Logistica',
      'mgr_dep': 'Ing. Prueba',
      'id_bra_fk': 1,
    });
    await db.insert(DbTables.vehicles, {
      'id_veh': 1,
      'num_veh': 'VEH-001',
      'plt_veh': 'PBA-1234',
      'mod_veh': 'Toyota Hilux',
      'chs_veh': 'CHS-001',
      'col_veh': 'Blanco',
      'yea_veh': 2023,
      'sta_veh': 'ACTIVE',
      'reg_veh': '2024-01-15',
      'eng_veh': 'MOT-001',
      'cap_veh': 5,
    });
    await db.insert(DbTables.drivers, {
      'id_drv': 1,
      'nid_drv': '1711223344',
      'fnm_drv': 'Jorge',
      'lnm_drv': 'Paredes',
      'lic_drv': 'LIC-C-001',
    });
    await db.insert(DbTables.checklistItems, {
      'id_cit': 1,
      'num_cit': 1,
      'des_cit': 'Limpieza y lavado de la unidad',
      'sta_cit': 'ACTIVE',
    });

    const inspectionUuid = '11111111-1111-1111-1111-111111111111';
    await db.insert(DbTables.inspections, {
      'uui_ins': inspectionUuid,
      'id_ins': null,
      'wsd_ins': '2026-12-21',
      'sta_ins': 'DRAFT',
      'id_dep_fk': 1,
      'id_veh_fk': 1,
      'id_drv_fk': 1,
      'id_usr_ins_fk': 1,
      'id_cvr_fk': 1,
      'ver_ins': 0,
    });

    await db.insert(DbTables.inspectionDetails, {
      'uui_ins_fk': inspectionUuid,
      'id_ins_fk': null,
      'id_cit_fk': 1,
      'dat_idt': '2026-12-21',
      'res_idt': null,
      'com_idt': 'Pendiente',
      'id_usr_rec_fk': 1,
    });

    await db.insert(DbTables.incidents, {
      'uui_inc': '22222222-2222-2222-2222-222222222222',
      'id_inc': null,
      'uui_ins_fk': inspectionUuid,
      'id_ins_fk': null,
      'occ_inc': '2026-12-21T08:30:00Z',
      'des_inc': 'Luz delantera derecha atenuada',
    });

    final rows = await db.query(
      DbTables.inspections,
      where: 'uui_ins = ?',
      whereArgs: [inspectionUuid],
    );
    expect(rows, hasLength(1));
    expect(rows.first['id_ins'], isNull);
    expect(rows.first['ver_ins'], 0);
  });

  test('sync_queue manages allowed statuses and rejects invalid values', () async {
    final dao = SyncQueueDao(db);
    final now = DateTime.utc(2026, 12, 24, 12, 0);

    final id = await dao.enqueue(
      SyncQueueItem(
        entityType: 'INSPECTION',
        entityUuid: '11111111-1111-1111-1111-111111111111',
        operation: 'CREATE',
        payload: '{"uuid":"11111111-1111-1111-1111-111111111111"}',
        createdAt: now,
        updatedAt: now,
      ),
    );

    final pending = await dao.findByStatus(SyncStatus.pending);
    expect(pending, hasLength(1));
    expect(pending.first.id, id);
    expect(pending.first.status, SyncStatus.pending);

    await dao.updateStatus(
      id: id,
      status: SyncStatus.conflict,
      retryCount: 1,
      lastError: 'Version desactualizada',
      updatedAt: now.add(const Duration(minutes: 1)),
    );

    final conflicts = await dao.findByStatus(SyncStatus.conflict);
    expect(conflicts, hasLength(1));
    expect(conflicts.first.retryCount, 1);
    expect(conflicts.first.lastError, 'Version desactualizada');

    await dao.updateStatus(id: id, status: SyncStatus.sent);
    expect(await dao.findByStatus(SyncStatus.sent), hasLength(1));

    await expectLater(
      db.insert(DbTables.syncQueue, {
        'ent_syq': 'INSPECTION',
        'uui_syq': '33333333-3333-3333-3333-333333333333',
        'opr_syq': 'CREATE',
        'pay_syq': '{}',
        'sta_syq': 'INVALID_STATUS',
        'ret_syq': 0,
        'cre_syq': now.toIso8601String(),
        'upd_syq': now.toIso8601String(),
      }),
      throwsA(isA<DatabaseException>()),
    );
  });
}
