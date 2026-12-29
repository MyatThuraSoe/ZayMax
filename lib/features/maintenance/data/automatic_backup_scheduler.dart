import 'dart:async';

import '../../../core/database/app_database.dart';
import '../../../core/logging/app_logger.dart';
import 'database_maintenance_service.dart';

class AutomaticBackupScheduler {
  AutomaticBackupScheduler({
    required AppDatabase database,
    required DatabaseMaintenanceService service,
    this.interval = const Duration(days: 1),
    this.onBackupComplete,
  })  : _database = database,
        _service = service;

  final AppDatabase _database;
  final DatabaseMaintenanceService _service;
  final Duration interval;
  final void Function()? onBackupComplete;
  Timer? _timer;
  bool _running = false;
  bool _disposed = false;

  void start() {
    unawaited(_runIfDue());
  }

  void dispose() {
    _disposed = true;
    _timer?.cancel();
  }

  Future<void> _runIfDue() async {
    if (_disposed || _running) return;
    _running = true;
    try {
      final lastBackup = await _service.latestAutomaticBackup();
      final now = DateTime.now();
      if (lastBackup == null || now.difference(lastBackup) >= interval) {
        final path = await _service.createAutomaticBackup(_database);
        onBackupComplete?.call();
        AppLogger.info('Automatic database backup created: $path');
      }
      final refreshedLastBackup = await _service.latestAutomaticBackup();
      _scheduleNext(
        refreshedLastBackup == null
            ? interval
            : interval - DateTime.now().difference(refreshedLastBackup),
      );
    } catch (error, stackTrace) {
      AppLogger.error(
        'Automatic database backup failed',
        error: error,
        stackTrace: stackTrace,
      );
      _scheduleNext(interval);
    } finally {
      _running = false;
    }
  }

  void _scheduleNext(Duration delay) {
    if (_disposed) return;
    _timer?.cancel();
    _timer = Timer(delay.isNegative ? Duration.zero : delay, _runIfDue);
  }
}
