import 'dart:async';

import '../../../core/database/app_database.dart';
import '../../../core/logging/app_logger.dart';
import '../../settings/data/organization_settings_repository_impl.dart';
import '../../settings/domain/entities/organization_settings_entities.dart';
import 'backup_passphrase_store.dart';
import 'database_maintenance_service.dart';

class BackupRunOutcome {
  const BackupRunOutcome.success(this.path)
      : error = null,
        errorCode = null;

  const BackupRunOutcome.failure({this.error, this.errorCode}) : path = null;

  final String? path;
  final String? error;
  final String? errorCode;

  bool get succeeded => path != null;
}

/// Computes the next scheduled backup occurrence for a frequency and local
/// `HH:mm` time of day.
DateTime computeNextBackupDue({
  required DateTime after,
  required String frequency,
  required String time,
}) {
  final parts = time.split(':');
  final hour = parts.isNotEmpty ? int.tryParse(parts[0]) ?? 2 : 2;
  final minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
  DateTime at(int year, int month, int day) =>
      DateTime(year, month, day, hour.clamp(0, 23), minute.clamp(0, 59));
  switch (frequency) {
    case 'weekly':
      var candidate = at(after.year, after.month, after.day);
      while (!candidate.isAfter(after)) {
        candidate = candidate.add(const Duration(days: 7));
      }
      return candidate;
    case 'monthly':
      var year = after.year;
      var month = after.month;
      var candidate = at(year, month, after.day);
      while (!candidate.isAfter(after)) {
        month += 1;
        if (month > 12) {
          month = 1;
          year += 1;
        }
        final lastDay = DateTime(year, month + 1, 0).day;
        candidate = at(year, month, after.day > lastDay ? lastDay : after.day);
      }
      return candidate;
    case 'daily':
    default:
      var candidate = at(after.year, after.month, after.day);
      if (!candidate.isAfter(after)) {
        candidate = candidate.add(const Duration(days: 1));
      }
      return candidate;
  }
}

class AutomaticBackupScheduler {
  AutomaticBackupScheduler({
    required AppDatabase database,
    required DatabaseMaintenanceService service,
    required String organizationId,
    OrganizationSettings? settings,
    BackupPassphraseStore passphraseStore = const BackupPassphraseStore(),
    DateTime Function()? clock,
    this.onBackupComplete,
  })  : _database = database,
        _service = service,
        _organizationId = organizationId,
        _settings = settings,
        _passphraseStore = passphraseStore,
        _clock = clock ?? DateTime.now;

  static const String passphraseMissingErrorCode = 'backup_passphrase_missing';

  final AppDatabase _database;
  final DatabaseMaintenanceService _service;
  final String _organizationId;
  OrganizationSettings? _settings;
  final BackupPassphraseStore _passphraseStore;
  final DateTime Function() _clock;
  final void Function()? onBackupComplete;
  Timer? _timer;
  bool _running = false;
  bool _disposed = false;

  void start() {
    if (_disposed) return;
    unawaited(_refreshSettingsAndSchedule());
  }

  void updateSettings(OrganizationSettings settings) {
    _settings = settings;
    if (_disposed) return;
    if (!settings.backupEnabled) {
      _timer?.cancel();
      return;
    }
    unawaited(_refreshSettingsAndSchedule());
  }

  Future<OrganizationSettings> _loadSettings() async {
    if (_settings != null) return _settings!;
    try {
      final loaded = await OrganizationSettingsRepositoryImpl(_database).read(
        _organizationId,
      );
      _settings = loaded;
      return loaded;
    } catch (_) {
      return OrganizationSettings.defaults;
    }
  }

  Future<void> _refreshSettingsAndSchedule() async {
    if (_disposed) return;
    try {
      final settings = await _loadSettings();
      if (!settings.backupEnabled) {
        _timer?.cancel();
        return;
      }
      final metadata = await _service.metadata(_database, _organizationId);
      final now = _clock();
      DateTime due;
      if (metadata?.nextDueAt != null) {
        due = metadata!.nextDueAt!;
      } else {
        // First run on this device: run once immediately, matching the legacy
        // scheduler behaviour of creating a backup when none exists yet.
        await _runBackup(settings, triggerReason: 'first_run');
        return;
      }
      if (!due.isAfter(now)) {
        await _runBackup(settings, triggerReason: 'due');
        return;
      }
      _scheduleNext(due.difference(now));
    } catch (error, stackTrace) {
      AppLogger.error(
        'Automatic backup scheduling failed',
        error: error,
        stackTrace: stackTrace,
      );
      _scheduleNext(const Duration(hours: 1));
    }
  }

  Future<void> _runScheduled() async {
    if (_disposed || _running) return;
    final settings = await _loadSettings();
    if (!settings.backupEnabled) return;
    final now = _clock();
    final metadata = await _service.metadata(_database, _organizationId);
    final due = metadata?.nextDueAt;
    if (due != null && due.isAfter(now)) {
      _scheduleNext(due.difference(now));
      return;
    }
    await _runBackup(settings, triggerReason: 'due');
  }

  Future<BackupRunOutcome> _runBackup(
    OrganizationSettings settings, {
    required String triggerReason,
  }) async {
    if (_running) {
      return const BackupRunOutcome.failure(error: 'Backup already running.');
    }
    _running = true;
    _timer?.cancel();
    try {
      final now = _clock();
      await _service.recordAttempt(
        database: _database,
        organizationId: _organizationId,
        at: now,
      );
      String? passphrase;
      if (settings.backupEncryptionEnabled) {
        passphrase = await _passphraseStore.read(_database, _organizationId);
        if (passphrase == null) {
          final nextDue = computeNextBackupDue(
            after: now,
            frequency: settings.backupFrequency,
            time: settings.backupTime,
          );
          await _service.recordFailure(
            database: _database,
            organizationId: _organizationId,
            at: now,
            error: passphraseMissingErrorCode,
            nextDueAt: nextDue,
          );
          final outcome = const BackupRunOutcome.failure(
            error: 'Encrypted backup is enabled but no passphrase is set.',
            errorCode: passphraseMissingErrorCode,
          );
          _scheduleAfter(settings, nextDue, now);
          return outcome;
        }
      }
      final directory =
          await _service.destinationDirectory(settings.backupDestination);
      final path = await _service.createAutomaticBackup(
        _database,
        destination: directory,
        retention: settings.backupRetentionCount,
        passphrase: passphrase,
      );
      final finished = _clock();
      final nextDue = computeNextBackupDue(
        after: finished,
        frequency: settings.backupFrequency,
        time: settings.backupTime,
      );
      await _service.recordSuccess(
        database: _database,
        organizationId: _organizationId,
        at: finished,
        backupPath: path,
        nextDueAt: nextDue,
      );
      AppLogger.info(
        'Automatic database backup created ($triggerReason): $path',
      );
      onBackupComplete?.call();
      _scheduleAfter(settings, nextDue, finished);
      return BackupRunOutcome.success(path);
    } catch (error, stackTrace) {
      AppLogger.error(
        'Automatic database backup failed',
        error: error,
        stackTrace: stackTrace,
      );
      final now = _clock();
      final nextDue = computeNextBackupDue(
        after: now,
        frequency: settings.backupFrequency,
        time: settings.backupTime,
      );
      try {
        await _service.recordFailure(
          database: _database,
          organizationId: _organizationId,
          at: now,
          error: '$error',
          nextDueAt: nextDue,
        );
      } catch (_) {
        // Metadata persistence must not mask the original failure.
      }
      _scheduleAfter(settings, nextDue, now);
      return BackupRunOutcome.failure(error: '$error');
    } finally {
      _running = false;
    }
  }

  void _scheduleAfter(
    OrganizationSettings settings,
    DateTime due,
    DateTime now,
  ) {
    if (_disposed || !settings.backupEnabled) return;
    _scheduleNext(due.difference(now));
  }

  void _scheduleNext(Duration delay) {
    if (_disposed) return;
    _timer?.cancel();
    _timer = Timer(
      delay.isNegative ? Duration.zero : delay,
      () => unawaited(_runScheduled()),
    );
  }

  /// Creates a backup immediately using the current settings, even when the
  /// scheduler is paused. Failures are recorded in the status metadata.
  Future<BackupRunOutcome> runNow() async {
    final settings = await _loadSettings();
    return _runBackup(settings, triggerReason: 'manual');
  }

  void dispose() {
    _disposed = true;
    _timer?.cancel();
  }
}
