import 'package:flutter/foundation.dart';

import 'sync_entities.dart';

@immutable
class SyncChangeDto {
  const SyncChangeDto({
    required this.entityType,
    required this.entityId,
    required this.operation,
    required this.payloadJson,
    required this.baseVersion,
    required this.localVersion,
    required this.deviceId,
    required this.updatedAt,
  });

  final String entityType;
  final String entityId;
  final SyncOperation operation;
  final String payloadJson;
  final int baseVersion;
  final int localVersion;
  final String deviceId;
  final DateTime updatedAt;

  Map<String, Object?> toJson() => {
        'entity_type': entityType,
        'entity_id': entityId,
        'operation': operation.code,
        'payload_json': payloadJson,
        'base_version': baseVersion,
        'local_version': localVersion,
        'device_id': deviceId,
        'updated_at': updatedAt.toIso8601String(),
      };

  factory SyncChangeDto.fromJson(Map<String, Object?> json) => SyncChangeDto(
        entityType: json['entity_type']! as String,
        entityId: json['entity_id']! as String,
        operation: SyncOperation.fromCode(json['operation']! as String),
        payloadJson: json['payload_json']! as String,
        baseVersion: json['base_version']! as int,
        localVersion: json['local_version']! as int,
        deviceId: json['device_id']! as String,
        updatedAt: DateTime.parse(json['updated_at']! as String),
      );
}

@immutable
class SyncPushRequest {
  const SyncPushRequest({
    required this.organizationId,
    required this.deviceId,
    required this.changes,
  });

  final String organizationId;
  final String deviceId;
  final List<SyncChangeDto> changes;

  Map<String, Object?> toJson() => {
        'organization_id': organizationId,
        'device_id': deviceId,
        'changes': changes.map((change) => change.toJson()).toList(),
      };
}

@immutable
class SyncPushResponse {
  const SyncPushResponse({
    required this.acceptedIds,
    required this.serverVersion,
    required this.conflicts,
  });

  final List<String> acceptedIds;
  final int serverVersion;
  final List<SyncConflictDto> conflicts;

  factory SyncPushResponse.fromJson(Map<String, Object?> json) =>
      SyncPushResponse(
        acceptedIds: (json['accepted_ids']! as List).cast<String>(),
        serverVersion: json['server_version']! as int,
        conflicts: (json['conflicts']! as List)
            .map(
              (item) => SyncConflictDto.fromJson(
                (item as Map).cast<String, Object?>(),
              ),
            )
            .toList(),
      );
}

@immutable
class SyncConflictDto {
  const SyncConflictDto({
    required this.entityType,
    required this.entityId,
    required this.serverVersion,
    required this.serverPayloadJson,
    required this.serverUpdatedAt,
  });

  final String entityType;
  final String entityId;
  final int serverVersion;
  final String serverPayloadJson;
  final DateTime serverUpdatedAt;

  factory SyncConflictDto.fromJson(Map<String, Object?> json) =>
      SyncConflictDto(
        entityType: json['entity_type']! as String,
        entityId: json['entity_id']! as String,
        serverVersion: json['server_version']! as int,
        serverPayloadJson: json['server_payload_json']! as String,
        serverUpdatedAt: DateTime.parse(json['server_updated_at']! as String),
      );
}

@immutable
class SyncPullRequest {
  const SyncPullRequest({
    required this.organizationId,
    required this.deviceId,
    required this.cursor,
    required this.limit,
  });

  final String organizationId;
  final String deviceId;
  final String? cursor;
  final int limit;

  Map<String, Object?> toJson() => {
        'organization_id': organizationId,
        'device_id': deviceId,
        'cursor': cursor,
        'limit': limit,
      };
}

@immutable
class SyncPullResponse {
  const SyncPullResponse({
    required this.changes,
    required this.nextCursor,
  });

  final List<SyncChangeDto> changes;
  final String? nextCursor;

  factory SyncPullResponse.fromJson(Map<String, Object?> json) =>
      SyncPullResponse(
        changes: (json['changes']! as List)
            .map(
              (item) => SyncChangeDto.fromJson(
                (item as Map).cast<String, Object?>(),
              ),
            )
            .toList(),
        nextCursor: json['next_cursor'] as String?,
      );
}

@immutable
class CloudAuthSession {
  const CloudAuthSession({
    required this.accessToken,
    required this.expiresAt,
    this.refreshToken,
  });

  final String accessToken;
  final String? refreshToken;
  final DateTime expiresAt;

  bool get isExpired => !expiresAt.isAfter(DateTime.now());
}

abstract interface class CloudAuthProvider {
  Future<CloudAuthSession?> currentSession();

  Future<CloudAuthSession> signIn({
    required String email,
    required String password,
  });

  Future<CloudAuthSession> refresh(String refreshToken);
}

abstract interface class SyncApiClient {
  Future<SyncPushResponse> push(SyncPushRequest request);

  Future<SyncPullResponse> pull(SyncPullRequest request);
}
