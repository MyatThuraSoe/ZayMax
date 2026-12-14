import 'dart:io';

import 'package:sqlite3/sqlite3.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/connection/open_connection.dart';

class DatabaseMaintenanceService {
  Future<String> backup(
    AppDatabase database,
    String destinationPath,
  ) async {
    final destination = File(destinationPath);
    await destination.parent.create(recursive: true);
    if (await destination.exists()) await destination.delete();
    await database.customStatement(
      'VACUUM INTO ?',
      [destination.absolute.path],
    );
    await validate(destination.absolute.path);
    return destination.absolute.path;
  }

  Future<void> restore(
    AppDatabase database,
    String sourcePath,
  ) async {
    await validate(sourcePath);
    await database.close();
    final destinationPath = await databaseFilePath();
    final destination = File(destinationPath);
    await destination.parent.create(recursive: true);
    final temporary = File('$destinationPath.restore');
    if (await temporary.exists()) await temporary.delete();
    await File(sourcePath).copy(temporary.path);
    await validate(temporary.path);
    if (await destination.exists()) await destination.delete();
    await temporary.rename(destinationPath);
    await _deleteSidecars(destinationPath);
    await validate(destinationPath);
  }

  Future<void> validate(String databasePath) async {
    final database = sqlite3.open(
      databasePath,
      mode: OpenMode.readOnly,
    );
    try {
      final version = database.userVersion;
      if (version < 10) {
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

  Future<void> _deleteSidecars(String databasePath) async {
    for (final suffix in ['-wal', '-shm', '-journal']) {
      final sidecar = File('${databasePath}$suffix');
      if (await sidecar.exists()) await sidecar.delete();
    }
  }
}
