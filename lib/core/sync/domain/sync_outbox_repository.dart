import '../domain/sync_entities.dart';

abstract interface class SyncOutboxRepository {
  Future<void> enqueue(SyncOutboxDraft draft);

  Future<List<SyncOutboxEntry>> pending({
    required String organizationId,
    int limit = 100,
  });

  Future<int> pendingCount(String organizationId);

  Future<void> markSending(String id);

  Future<void> markSent({
    required String id,
    required int serverVersion,
  });

  Future<void> markFailed({
    required String id,
    required String error,
  });
}
