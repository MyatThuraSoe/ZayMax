import 'dart:convert';

import '../domain/sync_entities.dart';
import '../domain/sync_outbox_repository.dart';

class SyncOutboxWriter {
  SyncOutboxWriter(this._repository);

  final SyncOutboxRepository _repository;

  Future<void> enqueue({
    required String organizationId,
    required String entityType,
    required String entityId,
    required SyncOperation operation,
    required Map<String, Object?> payload,
    required int baseVersion,
    required int localVersion,
    required String deviceId,
    String? userId,
  }) =>
      _repository.enqueue(
        SyncOutboxDraft(
          id:
              'sync:$entityType:$entityId:${operation.code}:$localVersion',
          organizationId: organizationId,
          entityType: entityType,
          entityId: entityId,
          operation: operation,
          payloadJson: jsonEncode(payload),
          baseVersion: baseVersion,
          localVersion: localVersion,
          deviceId: deviceId,
          userId: userId,
        ),
      );
}
