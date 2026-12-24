import 'package:sqflite/sqflite.dart';

import '../../core/sync/sync_queue_item.dart';
import '../../core/sync/sync_status.dart';
import '../tables/db_tables.dart';

class SyncQueueDao {
  const SyncQueueDao(this._db);

  final Database _db;

  Future<int> enqueue(SyncQueueItem item) {
    return _db.insert(DbTables.syncQueue, item.toMap());
  }

  Future<List<SyncQueueItem>> findByStatus(SyncStatus status) async {
    final rows = await _db.query(
      DbTables.syncQueue,
      where: 'sta_syq = ?',
      whereArgs: [status.value],
      orderBy: 'cre_syq ASC, id_syq ASC',
    );
    return rows.map(SyncQueueItem.fromMap).toList(growable: false);
  }

  Future<int> updateStatus({
    required int id,
    required SyncStatus status,
    int? retryCount,
    String? lastError,
    DateTime? updatedAt,
  }) {
    final values = <String, Object?>{
      'sta_syq': status.value,
      'err_syq': lastError,
      'upd_syq': (updatedAt ?? DateTime.now()).toUtc().toIso8601String(),
      'ret_syq': ?retryCount,
    };
    return _db.update(
      DbTables.syncQueue,
      values,
      where: 'id_syq = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteById(int id) {
    return _db.delete(
      DbTables.syncQueue,
      where: 'id_syq = ?',
      whereArgs: [id],
    );
  }
}
