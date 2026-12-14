import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/core_providers.dart';
import '../data/device_identity.dart';
import '../data/sync_outbox_repository_impl.dart';
import '../data/sync_outbox_writer.dart';
import '../domain/sync_outbox_repository.dart';

final syncOutboxRepositoryProvider = Provider<SyncOutboxRepository>((ref) {
  return SyncOutboxRepositoryImpl(ref.watch(appDatabaseProvider));
});

final syncOutboxWriterProvider = Provider<SyncOutboxWriter>((ref) {
  return SyncOutboxWriter(ref.watch(syncOutboxRepositoryProvider));
});

final deviceIdentityProvider = Provider<DeviceIdentityService>((ref) {
  return DeviceIdentityService(ref.watch(appDatabaseProvider));
});

final deviceIdProvider = FutureProvider<String>((ref) {
  return ref.watch(deviceIdentityProvider).getOrCreate();
});

final pendingSyncCountProvider =
    FutureProvider.family<int, String?>((ref, organizationId) {
  if (organizationId == null) return Future.value(0);
  return ref
      .watch(syncOutboxRepositoryProvider)
      .pendingCount(organizationId);
});
