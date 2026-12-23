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
      where: 'status = ?',
      whereArgs: [status.value],
      orderBy: 'created_at ASC, id ASC',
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
      'status': status.value,
      'last_error': lastError,
      'updated_at': (updatedAt ?? DateTime.now()).toUtc().toIso8601String(),
      'retry_count': ?retryCount,
    };
    return _db.update(
      DbTables.syncQueue,
      values,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteById(int id) {
    return _db.delete(
      DbTables.syncQueue,
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
