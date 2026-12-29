import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import '../../../app/config/app_config.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/connection/open_connection.dart';

class DatabaseMaintenanceService {
  DatabaseMaintenanceService({
    Future<String> Function()? databasePathProvider,
    DateTime Function()? clock,
  })  : _databasePathProvider = databasePathProvider ?? databaseFilePath,
        _clock = clock ?? DateTime.now;

  final Future<String> Function() _databasePathProvider;
  final DateTime Function() _clock;

  static const int automaticBackupRetention = 14;

  Future<String> backup(
    AppDatabase database,
    String destinationPath,
  ) async {
    final destination = File(destinationPath).absolute;
    final liveDatabasePath = File(await _databasePathProvider()).absolute.path;
    final destinationKey = p.normalize(destination.path).toLowerCase();
    final liveDatabaseKey = p.normalize(liveDatabasePath).toLowerCase();
    if (destinationKey == liveDatabaseKey) {
      throw ArgumentError('A backup cannot overwrite the live database.');
    }
    await destination.parent.create(recursive: true);

    final operationId = '${_clock().microsecondsSinceEpoch}-$pid';
    final temporary = File('${destination.path}.tmp-$operationId');
    final previous = File('${destination.path}.previous-$operationId');
    try {
      await database.customStatement(
        'VACUUM INTO ?',
        [temporary.path],
      );
      await validate(temporary.path);
      final hadDestination = await destination.exists();
      if (hadDestination) await destination.rename(previous.path);
      try {
        await temporary.rename(destination.path);
      } catch (_) {
        if (hadDestination && await previous.exists()) {
          await previous.rename(destination.path);
        }
        rethrow;
      }
      if (await previous.exists()) {
        try {
          await previous.delete();
        } on FileSystemException {
          // Keep the previous backup if cleanup is blocked; the new one is valid.
        }
      }
      return destination.path;
    } finally {
      if (await temporary.exists()) await temporary.delete();
      if (await previous.exists() && !await destination.exists()) {
        await previous.rename(destination.path);
      }
    }
  }

  Future<String> createAutomaticBackup(AppDatabase database) async {
    final databasePath = await _databasePathProvider();
    final directory = Directory(p.join(p.dirname(databasePath), 'backups'));
    await directory.create(recursive: true);
    final timestamp = _clock().toUtc().toIso8601String().replaceAll(':', '-');
    final path = p.join(directory.path, 'zaymax-auto-$timestamp.sqlite');
    final backupPath = await backup(database, path);
    await _pruneAutomaticBackups(directory);
    return backupPath;
  }

  Future<DateTime?> latestAutomaticBackup() async {
    final databasePath = await _databasePathProvider();
    final directory = Directory(p.join(p.dirname(databasePath), 'backups'));
    if (!await directory.exists()) return null;
    final backups = await _automaticBackupFiles(directory);
    if (backups.isEmpty) return null;
    backups.sort((a, b) => b.modified.compareTo(a.modified));
    return backups.first.modified;
  }

  Future<String> restore(
    AppDatabase database,
    String sourcePath,
  ) async {
    final source = File(sourcePath).absolute;
    final destinationPath = await _databasePathProvider();
    final destinationKey = p.normalize(source.path).toLowerCase();
    final liveDatabaseKey =
        p.normalize(File(destinationPath).absolute.path).toLowerCase();
    if (destinationKey == liveDatabaseKey) {
      throw ArgumentError('The live database cannot be restored onto itself.');
    }
    await validate(source.path);

    final destination = File(destinationPath);
    await destination.parent.create(recursive: true);
    final automaticBackupPath = await createAutomaticBackup(database);

    final uniqueId = '${_clock().microsecondsSinceEpoch}-$pid';
    final temporary = File('$destinationPath.restore-$uniqueId');
    final previous = File('$destinationPath.previous-$uniqueId');
    final failedRestore = File('$destinationPath.failed-$uniqueId');
    try {
      await source.copy(temporary.path);
      await validate(temporary.path);
      await database.close();
      await _deleteSidecars(destinationPath);

      final hadPrevious = await destination.exists();
      if (hadPrevious) await destination.rename(previous.path);
      try {
        await temporary.rename(destinationPath);
        await validate(destinationPath);
      } catch (_) {
        if (await destination.exists()) {
          await destination.rename(failedRestore.path);
        }
        if (hadPrevious && await previous.exists()) {
          await previous.rename(destinationPath);
        }
        rethrow;
      }
      if (await previous.exists()) {
        try {
          await previous.delete();
        } on FileSystemException {
          // Keep the rollback file if cleanup is blocked; the restore succeeded.
        }
      }
      return automaticBackupPath;
    } finally {
      if (await temporary.exists()) await temporary.delete();
      if (await previous.exists() && !await destination.exists()) {
        await previous.rename(destinationPath);
      }
      if (await failedRestore.exists()) {
        try {
          await failedRestore.delete();
        } on FileSystemException {
          // Leave an unusable replacement artifact rather than hide the outcome.
        }
      }
    }
  }

  Future<void> validate(String databasePath) async {
    final database = sqlite3.open(
      databasePath,
      mode: OpenMode.readOnly,
    );
    try {
      final version = database.userVersion;
      if (version < 10 || version > AppConfig.databaseSchemaVersion) {
        throw StateError('Unsupported database schema version: $version.');
      }
      final result = database.select('PRAGMA integrity_check');
      if (result.isEmpty || result.first['integrity_check'] != 'ok') {
        throw const FormatException('Database integrity check failed.');
      }
    } finally {
      database.close();
    }
  }

  Future<void> _pruneAutomaticBackups(Directory directory) async {
    final backups = await _automaticBackupFiles(directory);
    backups.sort((a, b) => b.modified.compareTo(a.modified));
    for (final backup in backups.skip(automaticBackupRetention)) {
      await backup.file.delete();
    }
  }

  Future<List<_AutomaticBackup>> _automaticBackupFiles(
    Directory directory,
  ) async {
    final files = <_AutomaticBackup>[];
    await for (final entity in directory.list()) {
      if (entity is! File ||
          !p.basename(entity.path).startsWith('zaymax-auto-') ||
          !entity.path.endsWith('.sqlite')) {
        continue;
      }
      files.add(_AutomaticBackup(entity, await entity.lastModified()));
    }
    return files;
  }

  Future<void> _deleteSidecars(String databasePath) async {
    for (final suffix in ['-wal', '-shm', '-journal']) {
      final sidecar = File('$databasePath$suffix');
      if (await sidecar.exists()) await sidecar.delete();
    }
  }
}

class _AutomaticBackup {
  const _AutomaticBackup(this.file, this.modified);

  final File file;
  final DateTime modified;
}
