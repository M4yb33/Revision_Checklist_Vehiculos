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

  test('crea todas las tablas requeridas sin almacenar contraseñas', () async {
    final tablesResult = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'",
    );
    final tableNames = tablesResult.map((row) => row['name']! as String).toSet();

    expect(
      tableNames,
      containsAll({
        DbTables.sucursal,
        DbTables.departamento,
        DbTables.vehiculos,
        DbTables.conductor,
        DbTables.itemRevision,
        DbTables.revision,
        DbTables.detalleRevision,
        DbTables.novedad,
        DbTables.syncQueue,
      }),
    );
    expect(tableNames, isNot(contains('usuario')));
  });

  test('permite guardar trabajo local con UUID_REV, COD_REV NULL y NUM_VRS', () async {
    await db.insert(DbTables.sucursal, {
      'id_suc': 1,
      'nom_suc': 'Sucursal Matriz',
      'dir_suc': 'Av. Principal 100',
    });
    await db.insert(DbTables.departamento, {
      'id_dep': 1,
      'nom_dep': 'Logistica',
      'jef_dep': 'Ing. Prueba',
      'id_suc_per': 1,
    });
    await db.insert(DbTables.vehiculos, {
      'id_veh': 1,
      'num_veh': 'VEH-001',
      'pla_veh': 'PBA-1234',
      'mod_veh': 'Toyota Hilux',
      'cha_veh': 'CHS-001',
      'col_veh': 'Blanco',
      'anio_veh': 2023,
      'est_veh': 'ACTIVO',
      'fec_reg_veh': '2024-01-15',
      'mot_veh': 'MOT-001',
      'cap_pas_veh': 5,
    });
    await db.insert(DbTables.conductor, {
      'id_con': 1,
      'ced_con': '1711223344',
      'nom1_con': 'Jorge',
      'ape1_con': 'Paredes',
      'lic_con': 'LIC-C-001',
    });
    await db.insert(DbTables.itemRevision, {
      'id_ite_rev': 1,
      'num_ite_rev': 1,
      'det_ite_rev': 'Limpieza y lavado de la unidad',
      'est_ite_rev': 'ACTIVO',
    });

    const uuidRev = '11111111-1111-1111-1111-111111111111';
    await db.insert(DbTables.revision, {
      'uuid_rev': uuidRev,
      'cod_rev': null,
      'fec_ini_rev': '2026-12-21',
      'est_rev': 'BORRADOR',
      'id_dep_per': 1,
      'id_veh_per': 1,
      'id_con_per': 1,
      'id_rev_per': 1,
      'id_ver_per': 1,
      'num_vrs': 0,
    });

    await db.insert(DbTables.detalleRevision, {
      'uuid_rev_per': uuidRev,
      'cod_rev_per': null,
      'id_ite_rev_per': 1,
      'fec_det_rev': '2026-12-21',
      'res_det_rev': null,
      'com_det': 'Pendiente',
      'id_usu_per': 1,
    });

    await db.insert(DbTables.novedad, {
      'uuid_nov': '22222222-2222-2222-2222-222222222222',
      'id_nov': null,
      'uuid_rev_per': uuidRev,
      'cod_rev_per': null,
      'fec_nov': '2026-12-21T08:30:00Z',
      'des_nov': 'Luz delantera derecha atenuada',
    });

    final revRows = await db.query(
      DbTables.revision,
      where: 'uuid_rev = ?',
      whereArgs: [uuidRev],
    );
    expect(revRows, hasLength(1));
    expect(revRows.first['cod_rev'], isNull);
    expect(revRows.first['num_vrs'], 0);
  });

  test('sync_queue gestiona estados permitidos y rechaza estados invalidos', () async {
    final dao = SyncQueueDao(db);
    final now = DateTime.utc(2026, 12, 23, 12, 0);

    final id = await dao.enqueue(
      SyncQueueItem(
        entityType: 'REVISION',
        entityUuid: '11111111-1111-1111-1111-111111111111',
        operation: 'CREATE',
        payload: '{"uuidRev":"11111111-1111-1111-1111-111111111111"}',
        createdAt: now,
        updatedAt: now,
      ),
    );

    final pendientes = await dao.findByStatus(SyncStatus.pendiente);
    expect(pendientes, hasLength(1));
    expect(pendientes.first.id, id);
    expect(pendientes.first.status, SyncStatus.pendiente);

    await dao.updateStatus(
      id: id,
      status: SyncStatus.conflicto,
      retryCount: 1,
      lastError: 'Version desactualizada',
      updatedAt: now.add(const Duration(minutes: 1)),
    );

    final conflictos = await dao.findByStatus(SyncStatus.conflicto);
    expect(conflictos, hasLength(1));
    expect(conflictos.first.retryCount, 1);
    expect(conflictos.first.lastError, 'Version desactualizada');

    await dao.updateStatus(id: id, status: SyncStatus.enviado);
    expect(await dao.findByStatus(SyncStatus.enviado), hasLength(1));

    await expectLater(
      db.insert(DbTables.syncQueue, {
        'entity_type': 'REVISION',
        'entity_uuid': '33333333-3333-3333-3333-333333333333',
        'operation': 'CREATE',
        'payload': '{}',
        'status': 'ESTADO_INVALIDO',
        'retry_count': 0,
        'created_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
      }),
      throwsA(isA<DatabaseException>()),
    );
  });
}
