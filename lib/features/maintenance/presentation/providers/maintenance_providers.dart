import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../settings/presentation/providers/organization_settings_providers.dart';
import '../../data/automatic_backup_scheduler.dart';
import '../../data/backup_passphrase_store.dart';
import '../../data/data_transfer_service.dart';
import '../../data/database_maintenance_service.dart';

final databaseMaintenanceServiceProvider = Provider<DatabaseMaintenanceService>(
  (ref) => DatabaseMaintenanceService(),
);

final backupPassphraseStoreProvider = Provider<BackupPassphraseStore>(
  (ref) => const BackupPassphraseStore(),
);

final automaticBackupSchedulerProvider =
    Provider.autoDispose<AutomaticBackupScheduler>((ref) {
  final session = ref.watch(sessionControllerProvider);
  final organizationId = session.business?.id;
  final settings = ref.watch(organizationSettingsProvider).value;
  final scheduler = AutomaticBackupScheduler(
    database: ref.watch(appDatabaseProvider),
    service: ref.watch(databaseMaintenanceServiceProvider),
    organizationId: organizationId ?? '',
    settings: settings,
    passphraseStore: ref.watch(backupPassphraseStoreProvider),
    onBackupComplete: () => ref.invalidate(backupMetadataProvider),
  );
  if (organizationId != null && session.status == SessionStatus.authenticated) {
    scheduler.start();
  }
  ref.onDispose(scheduler.dispose);
  return scheduler;
});

final lastAutomaticBackupProvider = FutureProvider<DateTime?>((ref) {
  final settings = ref.watch(organizationSettingsProvider).value;
  return ref
      .watch(databaseMaintenanceServiceProvider)
      .latestAutomaticBackup(
        destination: null,
      )
      .then((_) async {
    final service = ref.read(databaseMaintenanceServiceProvider);
    final directory =
        await service.destinationDirectory(settings?.backupDestination);
    return service.latestAutomaticBackup(destination: directory);
  });
});

final backupMetadataProvider = StreamProvider<BackupMetadataRow?>((ref) {
  final organizationId = ref.watch(sessionControllerProvider).business?.id;
  if (organizationId == null) return Stream.value(null);
  return ref.watch(databaseMaintenanceServiceProvider).watchMetadata(
        ref.watch(appDatabaseProvider),
        organizationId,
      );
});

final backupPassphraseConfiguredProvider = FutureProvider<bool>((ref) async {
  final organizationId = ref.watch(sessionControllerProvider).business?.id;
  if (organizationId == null) return false;
  return ref.watch(backupPassphraseStoreProvider).isConfigured(
        ref.watch(appDatabaseProvider),
        organizationId,
      );
});

final dataTransferServiceProvider = Provider<DataTransferService>((ref) {
  return DataTransferService(
    ref.watch(appDatabaseProvider),
    maintenanceService: ref.watch(databaseMaintenanceServiceProvider),
  );
});

/// Bumped after writing or deleting a backup file so the browser refreshes.
final backupBrowserRevisionProvider = StateProvider<int>((ref) => 0);

final backupBrowserProvider =
    FutureProvider.autoDispose<List<BackupFileInfo>>((ref) async {
  ref.watch(backupBrowserRevisionProvider);
  ref.watch(backupMetadataProvider);
  final destination =
      ref.watch(organizationSettingsProvider).value?.backupDestination;
  return ref.watch(databaseMaintenanceServiceProvider).listBackups(
        destinationPath: destination,
      );
});
