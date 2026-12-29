import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:zaymax/core/database/app_database.dart';
import 'package:zaymax/features/maintenance/data/database_maintenance_service.dart';

void main() {
  late Directory testDirectory;
  late String databasePath;
  late AppDatabase database;
  var databaseIsOpen = true;

  Future<void> createDatabaseFile(String path, String value) async {
    final file = File(path);
    await file.parent.create(recursive: true);
    final fixtureDatabase = AppDatabase.forTesting(NativeDatabase(File(path)));
    await fixtureDatabase.customStatement(
      'CREATE TABLE test_data(value TEXT NOT NULL)',
    );
    await fixtureDatabase.customStatement(
      'INSERT INTO test_data(value) VALUES (?)',
      [value],
    );
    await fixtureDatabase.close();
  }

  String readValue(String path) {
    final sqlite = sqlite3.open(path, mode: OpenMode.readOnly);
    try {
      return sqlite.select('SELECT value FROM test_data').first['value']
          as String;
    } finally {
      sqlite.close();
    }
  }

  setUp(() async {
    testDirectory = Directory(
      '.dart_tool/maintenance-tests/${DateTime.now().microsecondsSinceEpoch}',
    );
    await testDirectory.create(recursive: true);
    databasePath = '${testDirectory.path}/zaymax.sqlite';
    databaseIsOpen = true;
  });

  tearDown(() async {
    if (databaseIsOpen) await database.close();
    if (await testDirectory.exists()) {
      await testDirectory.delete(recursive: true);
    }
  });

  test('restore makes a safety backup before replacing the database', () async {
    final sourcePath = '${testDirectory.path}/restore.sqlite';
    await createDatabaseFile(databasePath, 'existing');
    await createDatabaseFile(sourcePath, 'restored');
    database = AppDatabase.forTesting(NativeDatabase(File(databasePath)));
    final service = DatabaseMaintenanceService(
      databasePathProvider: () async => databasePath,
    );

    final safetyBackupPath = await service.restore(database, sourcePath);
    databaseIsOpen = false;

    expect(File(safetyBackupPath).existsSync(), isTrue);
    expect(readValue(safetyBackupPath), 'existing');
    expect(readValue(databasePath), 'restored');
  });

  test('invalid restore leaves the original database in place and open',
      () async {
    final sourcePath = '${testDirectory.path}/invalid.sqlite';
    await createDatabaseFile(databasePath, 'existing');
    await createDatabaseFile(sourcePath, 'unsupported');
    final invalid = sqlite3.open(sourcePath);
    invalid.execute('PRAGMA user_version = 1');
    invalid.close();
    database = AppDatabase.forTesting(NativeDatabase(File(databasePath)));
    final service = DatabaseMaintenanceService(
      databasePathProvider: () async => databasePath,
    );

    await expectLater(
      service.restore(database, sourcePath),
      throwsA(isA<StateError>()),
    );

    expect(readValue(databasePath), 'existing');
    await database.customSelect('SELECT 1').get();
  });

  test('automatic backups retain only the newest fourteen files', () async {
    await createDatabaseFile(databasePath, 'current');
    database = AppDatabase.forTesting(NativeDatabase(File(databasePath)));
    var tick = 0;
    final service = DatabaseMaintenanceService(
      databasePathProvider: () async => databasePath,
      clock: () => DateTime.utc(2026, 1, 1).add(Duration(seconds: tick++)),
    );

    for (var i = 0; i < 15; i++) {
      await service.createAutomaticBackup(database);
    }

    final backups = Directory('${testDirectory.path}/backups')
        .listSync()
        .whereType<File>()
        .where((file) => file.path.endsWith('.sqlite'));
    expect(backups, hasLength(14));
  });
}
