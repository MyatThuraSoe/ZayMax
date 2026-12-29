import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../app/config/app_config.dart';

QueryExecutor openConnection() {
  return LazyDatabase(() async {
    final file = File(await databaseFilePath());
    return NativeDatabase.createInBackground(
      file,
      setup: (database) {
        database.execute('PRAGMA journal_mode = WAL');
        database.execute('PRAGMA synchronous = NORMAL');
        database.execute('PRAGMA busy_timeout = 5000');
      },
    );
  });
}

Future<String> databaseFilePath() async {
  final directory = await getApplicationSupportDirectory();
  final databaseDirectory = Directory(p.join(directory.path, 'database'));
  if (!databaseDirectory.existsSync()) {
    databaseDirectory.createSync(recursive: true);
  }
  return p.join(databaseDirectory.path, AppConfig.databaseName);
}
