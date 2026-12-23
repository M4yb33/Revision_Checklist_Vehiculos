import 'sync_status.dart';

class SyncQueueItem {
  const SyncQueueItem({
    this.id,
    required this.entityType,
    required this.entityUuid,
    required this.operation,
    required this.payload,
    this.status = SyncStatus.pendiente,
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
      'id': ?id,
      'entity_type': entityType,
      'entity_uuid': entityUuid,
      'operation': operation,
      'payload': payload,
      'status': status.value,
      'retry_count': retryCount,
      'last_error': lastError,
      'created_at': createdAt.toUtc().toIso8601String(),
      'updated_at': updatedAt.toUtc().toIso8601String(),
    };
  }

  factory SyncQueueItem.fromMap(Map<String, Object?> map) {
    return SyncQueueItem(
      id: map['id'] as int?,
      entityType: map['entity_type']! as String,
      entityUuid: map['entity_uuid']! as String,
      operation: map['operation']! as String,
      payload: map['payload']! as String,
      status: SyncStatus.fromValue(map['status']! as String),
      retryCount: map['retry_count']! as int,
      lastError: map['last_error'] as String?,
      createdAt: DateTime.parse(map['created_at']! as String),
      updatedAt: DateTime.parse(map['updated_at']! as String),
    );
  }
}
