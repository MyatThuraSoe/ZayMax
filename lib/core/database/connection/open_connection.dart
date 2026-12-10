import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../app/config/app_config.dart';

QueryExecutor openConnection() {
  return LazyDatabase(() async {
    final directory = await getApplicationSupportDirectory();
    final databaseDirectory = Directory(p.join(directory.path, 'database'));
    if (!databaseDirectory.existsSync()) {
      databaseDirectory.createSync(recursive: true);
    }
    final file = File(p.join(databaseDirectory.path, AppConfig.databaseName));
    return NativeDatabase.createInBackground(file);
  });
}
