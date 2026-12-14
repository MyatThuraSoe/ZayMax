import 'package:drift/drift.dart';

import '../../database/app_database.dart';
import '../domain/sync_entities.dart';
import '../domain/sync_outbox_repository.dart';

class SyncOutboxRepositoryImpl implements SyncOutboxRepository {
  SyncOutboxRepositoryImpl(this._database);

  final AppDatabase _database;

  @override
  Future<void> enqueue(SyncOutboxDraft draft) async {
    await _database.customStatement(
      'INSERT OR IGNORE INTO sync_outbox '
      '(id, organization_id, entity_type, entity_id, operation, payload_json, '
      'base_version, local_version, device_id, user_id, status, attempt_count, '
      'created_at, updated_at) '
      'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0, ?, ?)',
      [
        draft.id,
        draft.organizationId,
        draft.entityType,
        draft.entityId,
        draft.operation.code,
        draft.payloadJson,
        draft.baseVersion,
        draft.localVersion,
        draft.deviceId,
        draft.userId,
        SyncOutboxStatus.pending.code,
        DateTime.now().toIso8601String(),
        DateTime.now().toIso8601String(),
      ],
    );
  }

  @override
  Future<List<SyncOutboxEntry>> pending({
    required String organizationId,
    int limit = 100,
  }) async {
    final rows = await _database.customSelect(
      'SELECT id, organization_id, entity_type, entity_id, operation, '
      'payload_json, base_version, local_version, device_id, user_id, '
      'status, attempt_count, last_error, created_at, updated_at, sent_at, '
      'server_version FROM sync_outbox '
      'WHERE organization_id = ? AND status IN (?, ?) '
      'ORDER BY created_at LIMIT ?',
      variables: [
        Variable.withString(organizationId),
        Variable.withString(SyncOutboxStatus.pending.code),
        Variable.withString(SyncOutboxStatus.failed.code),
        Variable.withInt(limit),
      ],
    ).get();
    return rows.map(_map).toList();
  }

  @override
  Future<int> pendingCount(String organizationId) async {
    final row = await _database.customSelect(
      'SELECT COUNT(*) AS count FROM sync_outbox '
      'WHERE organization_id = ? AND status IN (?, ?)',
      variables: [
        Variable.withString(organizationId),
        Variable.withString(SyncOutboxStatus.pending.code),
        Variable.withString(SyncOutboxStatus.failed.code),
      ],
    ).getSingle();
    return row.read<int>('count');
  }

  @override
  Future<void> markSending(String id) async {
    await _database.customStatement(
      'UPDATE sync_outbox SET status = ?, attempt_count = attempt_count + 1, '
      'updated_at = ? WHERE id = ?',
      [SyncOutboxStatus.sending.code, DateTime.now().toIso8601String(), id],
    );
  }

  @override
  Future<void> markSent({
    required String id,
    required int serverVersion,
  }) async {
    final now = DateTime.now().toIso8601String();
    await _database.customStatement(
      'UPDATE sync_outbox SET status = ?, sent_at = ?, server_version = ?, '
      'updated_at = ? WHERE id = ?',
      [SyncOutboxStatus.sent.code, now, serverVersion, now, id],
    );
  }

  @override
  Future<void> markFailed({
    required String id,
    required String error,
  }) async {
    await _database.customStatement(
      'UPDATE sync_outbox SET status = ?, last_error = ?, updated_at = ? '
      'WHERE id = ?',
      [
        SyncOutboxStatus.failed.code,
        error,
        DateTime.now().toIso8601String(),
        id,
      ],
    );
  }

  SyncOutboxEntry _map(QueryRow row) => SyncOutboxEntry(
        id: row.read<String>('id'),
        organizationId: row.read<String>('organization_id'),
        entityType: row.read<String>('entity_type'),
        entityId: row.read<String>('entity_id'),
        operation: SyncOperation.fromCode(row.read<String>('operation')),
        payloadJson: row.read<String>('payload_json'),
        baseVersion: row.read<int>('base_version'),
        localVersion: row.read<int>('local_version'),
        deviceId: row.read<String>('device_id'),
        userId: row.read<String?>('user_id'),
        status: SyncOutboxStatus.fromCode(row.read<String>('status')),
        attemptCount: row.read<int>('attempt_count'),
        lastError: row.read<String?>('last_error'),
        createdAt: DateTime.parse(row.read<String>('created_at')),
        updatedAt: DateTime.parse(row.read<String>('updated_at')),
        sentAt: _parseNullableDate(row.read<String?>('sent_at')),
        serverVersion: row.read<int?>('server_version'),
      );
}

DateTime? _parseNullableDate(String? value) =>
    value == null ? null : DateTime.parse(value);
