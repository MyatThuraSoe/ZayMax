import 'dart:io';

import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import '../../../app/config/app_config.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/connection/open_connection.dart';
import 'backup_cipher.dart';

enum BackupFileKind { database, json }

enum BackupFileSource { manual, automatic }

class BackupFileInfo {
  const BackupFileInfo({
    required this.path,
    required this.name,
    required this.sizeBytes,
    required this.createdAt,
    required this.kind,
    required this.source,
    required this.sealed,
  });

  final String path;
  final String name;
  final int sizeBytes;
  final DateTime createdAt;
  final BackupFileKind kind;
  final BackupFileSource source;
  final bool sealed;
}

class DatabaseMaintenanceService {
  DatabaseMaintenanceService({
    Future<String> Function()? databasePathProvider,
    DateTime Function()? clock,
    BackupCipher cipher = const BackupCipher(),
  })  : _databasePathProvider = databasePathProvider ?? databaseFilePath,
        _clock = clock ?? DateTime.now,
        _cipher = cipher;

  final Future<String> Function() _databasePathProvider;
  final DateTime Function() _clock;
  final BackupCipher _cipher;

  static const int automaticBackupRetention = 14;
  static const String encryptedExtension = '.zmxenc';

  Future<Directory> defaultBackupDirectory() async {
    final databasePath = await _databasePathProvider();
    return Directory(p.join(p.dirname(databasePath), 'backups'));
  }

  Future<Directory> destinationDirectory([String? configuredPath]) async {
    final trimmed = configuredPath?.trim() ?? '';
    if (trimmed.isNotEmpty) return Directory(trimmed);
    return defaultBackupDirectory();
  }

  Future<String> backup(
    AppDatabase database,
    String destinationPath, {
    String? passphrase,
  }) async {
    final destination = File(destinationPath).absolute;
    final liveDatabasePath = File(await _databasePathProvider()).absolute.path;
    final destinationKey = p.normalize(destination.path).toLowerCase();
    final liveDatabaseKey = p.normalize(liveDatabasePath).toLowerCase();
    if (destinationKey == liveDatabaseKey) {
      throw ArgumentError('A backup cannot overwrite the live database.');
    }
    final trimmedPassphrase = passphrase?.trim() ?? '';
    final encrypt = trimmedPassphrase.isNotEmpty;
    await destination.parent.create(recursive: true);

    final operationId = '${_clock().microsecondsSinceEpoch}-$pid';
    final plainTemporary = File('${destination.path}.plain-$operationId');
    final temporary = File('${destination.path}.tmp-$operationId');
    final previous = File('${destination.path}.previous-$operationId');
    try {
      await database.customStatement(
        'VACUUM INTO ?',
        [plainTemporary.path],
      );
      await validate(plainTemporary.path);
      File staged;
      if (encrypt) {
        final clear = await plainTemporary.readAsBytes();
        final sealed = await _cipher.seal(
          plaintext: clear,
          passphrase: trimmedPassphrase,
        );
        await temporary.writeAsBytes(sealed, flush: true);
        staged = temporary;
      } else {
        staged = plainTemporary;
      }
      final hadDestination = await destination.exists();
      if (hadDestination) await destination.rename(previous.path);
      try {
        await staged.rename(destination.path);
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
      if (await plainTemporary.exists()) {
        try {
          await plainTemporary.delete();
        } on FileSystemException {
          // Ignore cleanup failures for plaintext staging files.
        }
      }
      if (await temporary.exists()) await temporary.delete();
      if (await previous.exists() && !await destination.exists()) {
        await previous.rename(destination.path);
      }
    }
  }

  Future<String> createAutomaticBackup(
    AppDatabase database, {
    Directory? destination,
    int retention = automaticBackupRetention,
    String? passphrase,
  }) async {
    final directory = destination ?? await defaultBackupDirectory();
    await directory.create(recursive: true);
    final trimmedPassphrase = passphrase?.trim() ?? '';
    final timestamp = _clock()
        .toUtc()
        .toIso8601String()
        .replaceAll(':', '-')
        .replaceAll('.', '-');
    final extension =
        trimmedPassphrase.isEmpty ? '.sqlite' : encryptedExtension;
    final path = p.join(directory.path, 'zaymax-auto-$timestamp$extension');
    final backupPath = await backup(
      database,
      path,
      passphrase: trimmedPassphrase.isEmpty ? null : trimmedPassphrase,
    );
    await _pruneAutomaticBackups(directory, retention);
    return backupPath;
  }

  /// Creates a plain safety snapshot in the default backup directory before a
  /// destructive operation such as restore or JSON replace-import.
  Future<String> createSafetyBackup(
    AppDatabase database, {
    String prefix = 'pre-restore',
  }) async {
    final directory = await defaultBackupDirectory();
    await directory.create(recursive: true);
    final timestamp = _clock()
        .toUtc()
        .toIso8601String()
        .replaceAll(':', '-')
        .replaceAll('.', '-');
    final path = p.join(directory.path, 'zaymax-$prefix-$timestamp.sqlite');
    return backup(database, path);
  }

  Future<DateTime?> latestAutomaticBackup({Directory? destination}) async {
    final directory = destination ?? await defaultBackupDirectory();
    if (!await directory.exists()) return null;
    final backups = await _automaticBackupFiles(directory);
    if (backups.isEmpty) return null;
    backups.sort((a, b) => b.modified.compareTo(a.modified));
    return backups.first.modified;
  }

  Future<List<BackupFileInfo>> listBackups({
    String? destinationPath,
  }) async {
    final directory = await destinationDirectory(destinationPath);
    if (!await directory.exists()) return const [];
    final files = <BackupFileInfo>[];
    await for (final entity in directory.list()) {
      if (entity is! File) continue;
      final name = p.basename(entity.path);
      if (!name.startsWith('zaymax-')) continue;
      final lower = name.toLowerCase();
      final isJson = lower.endsWith('.json');
      final isSqlite = lower.endsWith('.sqlite') ||
          lower.endsWith('.sqlite3') ||
          lower.endsWith('.db');
      final isEncrypted = lower.endsWith(encryptedExtension);
      if (!isJson && !isSqlite && !isEncrypted) continue;
      final stat = await entity.stat();
      final sealed = isEncrypted || await isSealedFile(entity.path);
      files.add(
        BackupFileInfo(
          path: entity.path,
          name: name,
          sizeBytes: stat.size,
          createdAt: stat.modified,
          kind: isJson ? BackupFileKind.json : BackupFileKind.database,
          source: name.startsWith('zaymax-auto-')
              ? BackupFileSource.automatic
              : BackupFileSource.manual,
          sealed: sealed,
        ),
      );
    }
    files.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return files;
  }

  Future<bool> isSealedFile(String path) async {
    final file = File(path);
    if (!await file.exists()) return false;
    final raf = await file.open();
    try {
      final header = await raf.read(BackupCipher.magic.length);
      return BackupCipher.looksSealed(header);
    } on FileSystemException {
      return false;
    } finally {
      await raf.close();
    }
  }

  Future<void> deleteBackup(String path) async {
    final file = File(path).absolute;
    final liveDatabasePath = File(await _databasePathProvider()).absolute.path;
    if (p.normalize(file.path).toLowerCase() ==
        p.normalize(liveDatabasePath).toLowerCase()) {
      throw ArgumentError('The live database cannot be deleted as a backup.');
    }
    if (await file.exists()) await file.delete();
  }

  Future<String> restore(
    AppDatabase database,
    String sourcePath, {
    String? passphrase,
  }) async {
    final source = File(sourcePath).absolute;
    final destinationPath = await _databasePathProvider();
    final destinationKey = p.normalize(source.path).toLowerCase();
    final liveDatabaseKey =
        p.normalize(File(destinationPath).absolute.path).toLowerCase();
    if (destinationKey == liveDatabaseKey) {
      throw ArgumentError('The live database cannot be restored onto itself.');
    }
    Directory? decryptDirectory;
    File? decrypted;
    try {
      File plainSource = source;
      if (await isSealedFile(source.path)) {
        final trimmed = passphrase?.trim() ?? '';
        if (trimmed.isEmpty) {
          throw const BackupPassphraseRequiredException();
        }
        final sealed = await source.readAsBytes();
        final clear = await _cipher.open(sealed: sealed, passphrase: trimmed);
        decryptDirectory = await Directory.systemTemp.createTemp(
          'zaymax-restore-',
        );
        decrypted = File(p.join(decryptDirectory.path, 'restored.sqlite'));
        await decrypted.writeAsBytes(clear, flush: true);
        plainSource = decrypted;
      }
      await validate(plainSource.path);

      final destination = File(destinationPath);
      await destination.parent.create(recursive: true);
      final automaticBackupPath = await createAutomaticBackup(database);

      final uniqueId = '${_clock().microsecondsSinceEpoch}-$pid';
      final temporary = File('$destinationPath.restore-$uniqueId');
      final previous = File('$destinationPath.previous-$uniqueId');
      final failedRestore = File('$destinationPath.failed-$uniqueId');
      try {
        await plainSource.copy(temporary.path);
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
    } finally {
      if (await decrypted?.exists() ?? false) {
        try {
          await decrypted!.delete();
        } on FileSystemException {
          // Ignore temp cleanup failures.
        }
      }
      if (decryptDirectory != null && await decryptDirectory.exists()) {
        try {
          await decryptDirectory.delete(recursive: true);
        } on FileSystemException {
          // Ignore temp cleanup failures.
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

  Future<BackupMetadataRow?> metadata(
    AppDatabase database,
    String organizationId,
  ) =>
      (database.select(database.backupMetadata)
            ..where((row) => row.organizationId.equals(organizationId)))
          .getSingleOrNull();

  Stream<BackupMetadataRow?> watchMetadata(
    AppDatabase database,
    String organizationId,
  ) =>
      (database.select(database.backupMetadata)
            ..where((row) => row.organizationId.equals(organizationId)))
          .watchSingleOrNull();

  Future<void> recordAttempt({
    required AppDatabase database,
    required String organizationId,
    required DateTime at,
  }) async {
    final existing = await metadata(database, organizationId);
    await database.into(database.backupMetadata).insertOnConflictUpdate(
          BackupMetadataCompanion.insert(
            organizationId: organizationId,
            lastAttemptAt: Value(at),
            lastSuccessAt: Value(existing?.lastSuccessAt),
            lastError: Value(existing?.lastError),
            lastBackupPath: Value(existing?.lastBackupPath),
            nextDueAt: Value(existing?.nextDueAt),
            updatedAt: Value(at),
          ),
        );
  }

  Future<void> recordSuccess({
    required AppDatabase database,
    required String organizationId,
    required DateTime at,
    required String backupPath,
    required DateTime? nextDueAt,
  }) async {
    await database.into(database.backupMetadata).insertOnConflictUpdate(
          BackupMetadataCompanion.insert(
            organizationId: organizationId,
            lastAttemptAt: Value(at),
            lastSuccessAt: Value(at),
            lastError: const Value(null),
            lastBackupPath: Value(backupPath),
            nextDueAt: Value(nextDueAt),
            updatedAt: Value(at),
          ),
        );
  }

  Future<void> recordFailure({
    required AppDatabase database,
    required String organizationId,
    required DateTime at,
    required String error,
    required DateTime? nextDueAt,
  }) async {
    final existing = await metadata(database, organizationId);
    await database.into(database.backupMetadata).insertOnConflictUpdate(
          BackupMetadataCompanion.insert(
            organizationId: organizationId,
            lastAttemptAt: Value(at),
            lastSuccessAt: Value(existing?.lastSuccessAt),
            lastError:
                Value(error.length > 500 ? error.substring(0, 500) : error),
            lastBackupPath: Value(existing?.lastBackupPath),
            nextDueAt: Value(nextDueAt),
            updatedAt: Value(at),
          ),
        );
  }

  Future<void> setNextDue({
    required AppDatabase database,
    required String organizationId,
    required DateTime? nextDueAt,
    required DateTime at,
  }) async {
    final existing = await metadata(database, organizationId);
    await database.into(database.backupMetadata).insertOnConflictUpdate(
          BackupMetadataCompanion.insert(
            organizationId: organizationId,
            lastAttemptAt: Value(existing?.lastAttemptAt),
            lastSuccessAt: Value(existing?.lastSuccessAt),
            lastError: Value(existing?.lastError),
            lastBackupPath: Value(existing?.lastBackupPath),
            nextDueAt: Value(nextDueAt),
            updatedAt: Value(at),
          ),
        );
  }

  Future<void> _pruneAutomaticBackups(
    Directory directory,
    int retention,
  ) async {
    final effectiveRetention = retention < 3 ? 3 : retention;
    final backups = await _automaticBackupFiles(directory);
    backups.sort((a, b) => b.modified.compareTo(a.modified));
    for (final backup in backups.skip(effectiveRetention)) {
      await backup.file.delete();
    }
  }

  Future<List<_AutomaticBackup>> _automaticBackupFiles(
    Directory directory,
  ) async {
    final files = <_AutomaticBackup>[];
    await for (final entity in directory.list()) {
      if (entity is! File) continue;
      final name = p.basename(entity.path);
      if (!name.startsWith('zaymax-auto-')) continue;
      if (!name.endsWith('.sqlite') && !name.endsWith(encryptedExtension)) {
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
