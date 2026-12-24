import 'sync_status.dart';

class SyncQueueItem {
  const SyncQueueItem({
    this.id,
    required this.entityType,
    required this.entityUuid,
    required this.operation,
    required this.payload,
    this.status = SyncStatus.pending,
    this.retryCount = 0,
    this.lastError,
    required this.createdAt,
    required this.updatedAt,
  });

  final int? id;
  final String entityType;
  final String entityUuid;
  final String operation;
  final String payload;
  final SyncStatus status;
  final int retryCount;
  final String? lastError;
  final DateTime createdAt;
  final DateTime updatedAt;

  Map<String, Object?> toMap() {
    return {
      'id_syq': ?id,
      'ent_syq': entityType,
      'uui_syq': entityUuid,
      'opr_syq': operation,
      'pay_syq': payload,
      'sta_syq': status.value,
      'ret_syq': retryCount,
      'err_syq': lastError,
      'cre_syq': createdAt.toUtc().toIso8601String(),
      'upd_syq': updatedAt.toUtc().toIso8601String(),
    };
  }

  factory SyncQueueItem.fromMap(Map<String, Object?> map) {
    return SyncQueueItem(
      id: map['id_syq'] as int?,
      entityType: map['ent_syq']! as String,
      entityUuid: map['uui_syq']! as String,
      operation: map['opr_syq']! as String,
      payload: map['pay_syq']! as String,
      status: SyncStatus.fromValue(map['sta_syq']! as String),
      retryCount: map['ret_syq']! as int,
      lastError: map['err_syq'] as String?,
      createdAt: DateTime.parse(map['cre_syq']! as String),
      updatedAt: DateTime.parse(map['upd_syq']! as String),
    );
  }
}
