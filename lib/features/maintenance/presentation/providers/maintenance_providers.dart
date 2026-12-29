import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/core_providers.dart';
import '../../data/automatic_backup_scheduler.dart';
import '../../data/database_maintenance_service.dart';

final databaseMaintenanceServiceProvider = Provider<DatabaseMaintenanceService>(
  (ref) => DatabaseMaintenanceService(),
);

final automaticBackupSchedulerProvider =
    Provider.autoDispose<AutomaticBackupScheduler>((ref) {
  final scheduler = AutomaticBackupScheduler(
    database: ref.watch(appDatabaseProvider),
    service: ref.watch(databaseMaintenanceServiceProvider),
    onBackupComplete: () => ref.invalidate(lastAutomaticBackupProvider),
  );
  scheduler.start();
  ref.onDispose(scheduler.dispose);
  return scheduler;
});

final lastAutomaticBackupProvider = FutureProvider<DateTime?>(
  (ref) =>
      ref.watch(databaseMaintenanceServiceProvider).latestAutomaticBackup(),
);
