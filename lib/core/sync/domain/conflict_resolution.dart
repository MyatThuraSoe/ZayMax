import 'sync_contracts.dart';

enum ConflictResolution {
  useLocal,
  useRemote,
  merge,
}

abstract interface class SyncConflictResolver {
  ConflictResolution resolve({
    required SyncChangeDto local,
    required SyncConflictDto remote,
  });
}

class LastWriteWinsConflictResolver implements SyncConflictResolver {
  const LastWriteWinsConflictResolver();

  @override
  ConflictResolution resolve({
    required SyncChangeDto local,
    required SyncConflictDto remote,
  }) =>
      remote.serverUpdatedAt.isAfter(local.updatedAt)
          ? ConflictResolution.useRemote
          : ConflictResolution.useLocal;
}
