import '../../database/app_database.dart';
import '../../database/daos/sync_queue_dao.dart';
import '../../database/tables/db_tables.dart';
import 'sync_status.dart';

/// Lightweight summary of a locally stored inspection for the Home dashboard.
class LocalInspectionSummary {
  const LocalInspectionSummary({
    required this.uuid,
    required this.weekStartDate,
    required this.status,
    this.licensePlate,
  });

  final String uuid;
  final String weekStartDate;
  final String status;
  final String? licensePlate;
}

/// Reads the number of pending operations stored in SQLite `sync_queue`.
typedef PendingSyncCountLoader = Future<int> Function();

/// Reads the number of local inspections stored in SQLite `inspections`.
typedef LocalInspectionCountLoader = Future<int> Function();

/// Reads up to [limit] most recent local inspections from SQLite.
typedef RecentInspectionsLoader = Future<List<LocalInspectionSummary>> Function(
  int limit,
);

/// Default SQLite-backed counter and recent-summary reader for the Home dashboard.
class PendingSyncCounter {
  PendingSyncCounter({
    AppDatabase? appDatabase,
    PendingSyncCountLoader? loader,
    LocalInspectionCountLoader? inspectionsLoader,
    LocalInspectionCountLoader? draftInspectionsLoader,
    RecentInspectionsLoader? recentInspectionsLoader,
  })  : _appDatabase = appDatabase,
        _loader = loader,
        _inspectionsLoader = inspectionsLoader,
        _draftInspectionsLoader = draftInspectionsLoader,
        _recentInspectionsLoader = recentInspectionsLoader;

  final AppDatabase? _appDatabase;
  final PendingSyncCountLoader? _loader;
  final LocalInspectionCountLoader? _inspectionsLoader;
  final LocalInspectionCountLoader? _draftInspectionsLoader;
  final RecentInspectionsLoader? _recentInspectionsLoader;

  Future<int> countPending() async {
    if (_loader != null) {
      return _loader();
    }
    try {
      final db = await (_appDatabase ?? AppDatabase()).database;
      final pending = await SyncQueueDao(db).findByStatus(SyncStatus.pending);
      return pending.length;
    } catch (_) {
      return 0;
    }
  }

  Future<int> countLocalInspections() async {
    if (_inspectionsLoader != null) {
      return _inspectionsLoader();
    }
    if (_recentInspectionsLoader != null) {
      return (await _recentInspectionsLoader(3)).length;
    }
    if (_loader != null && _appDatabase == null) {
      return 0;
    }
    try {
      final db = await (_appDatabase ?? AppDatabase()).database;
      final rows = await db.rawQuery(
        'SELECT COUNT(*) AS total FROM ${DbTables.inspections}',
      );
      return (rows.first['total'] as num?)?.toInt() ?? 0;
    } catch (_) {
      return 0;
    }
  }

  /// Counts local inspections currently in `DRAFT` ("en curso") state.
  Future<int> countDraftInspections() async {
    if (_draftInspectionsLoader != null) {
      return _draftInspectionsLoader();
    }
    if (_recentInspectionsLoader != null) {
      final recent = await _recentInspectionsLoader(50);
      return recent
          .where((item) => item.status.toUpperCase() == 'DRAFT')
          .length;
    }
    if (_loader != null && _appDatabase == null) {
      return 0;
    }
    try {
      final db = await (_appDatabase ?? AppDatabase()).database;
      final rows = await db.rawQuery(
        "SELECT COUNT(*) AS total FROM ${DbTables.inspections} WHERE UPPER(sta_ins) = 'DRAFT'",
      );
      return (rows.first['total'] as num?)?.toInt() ?? 0;
    } catch (_) {
      return 0;
    }
  }

  Future<List<LocalInspectionSummary>> loadRecentInspections({
    int limit = 3,
  }) async {
    if (_recentInspectionsLoader != null) {
      final items = await _recentInspectionsLoader(limit);
      return items.take(limit).toList(growable: false);
    }
    if (_loader != null && _appDatabase == null) {
      return const [];
    }
    try {
      final db = await (_appDatabase ?? AppDatabase()).database;
      final rows = await db.rawQuery(
        '''
        SELECT i.uui_ins, i.wsd_ins, i.sta_ins, v.plt_veh
        FROM ${DbTables.inspections} i
        LEFT JOIN ${DbTables.vehicles} v ON v.id_veh = i.id_veh_fk
        ORDER BY i.wsd_ins DESC, i.uui_ins DESC
        LIMIT ?
        ''',
        [limit],
      );
      return rows
          .map(
            (row) => LocalInspectionSummary(
              uuid: row['uui_ins']?.toString() ?? '',
              weekStartDate: row['wsd_ins']?.toString() ?? '',
              status: row['sta_ins']?.toString() ?? '',
              licensePlate: row['plt_veh']?.toString(),
            ),
          )
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }
}
