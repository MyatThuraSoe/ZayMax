import 'package:flutter/foundation.dart';

enum SyncOperation {
  upsert('upsert'),
  delete('delete');

  const SyncOperation(this.code);
  final String code;

  static SyncOperation fromCode(String code) =>
      values.firstWhere((value) => value.code == code);
}

enum SyncOutboxStatus {
  pending('pending'),
  sending('sending'),
  sent('sent'),
  failed('failed');

  const SyncOutboxStatus(this.code);
  final String code;

  static SyncOutboxStatus fromCode(String code) =>
      values.firstWhere((value) => value.code == code);
}

@immutable
class SyncOutboxDraft {
  const SyncOutboxDraft({
    required this.id,
    required this.organizationId,
    required this.entityType,
    required this.entityId,
    required this.operation,
    required this.payloadJson,
    required this.baseVersion,
    required this.localVersion,
    required this.deviceId,
    this.userId,
  });

  final String id;
  final String organizationId;
  final String entityType;
  final String entityId;
  final SyncOperation operation;
  final String payloadJson;
  final int baseVersion;
  final int localVersion;
  final String deviceId;
  final String? userId;
}

@immutable
class SyncOutboxEntry {
  const SyncOutboxEntry({
    required this.id,
    required this.organizationId,
    required this.entityType,
    required this.entityId,
    required this.operation,
    required this.payloadJson,
    required this.baseVersion,
    required this.localVersion,
    required this.deviceId,
    required this.status,
    required this.attemptCount,
    required this.createdAt,
    required this.updatedAt,
    this.userId,
    this.lastError,
    this.sentAt,
    this.serverVersion,
  });

  final String id;
  final String organizationId;
  final String entityType;
  final String entityId;
  final SyncOperation operation;
  final String payloadJson;
  final int baseVersion;
  final int localVersion;
  final String deviceId;
  final String? userId;
  final SyncOutboxStatus status;
  final int attemptCount;
  final String? lastError;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? sentAt;
  final int? serverVersion;
}
