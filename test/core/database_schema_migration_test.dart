import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:zaymax/core/database/app_database.dart';

void main() {
  test('schema v20 migration adds customer credit limit with zero default',
      () async {
    final directory =
        await Directory.systemTemp.createTemp('zaymax-migration-');
    addTearDown(() => directory.delete(recursive: true));
    final file = File('${directory.path}\\legacy.sqlite');
    final legacy = sqlite3.open(file.path);
    legacy.execute('''
	  CREATE TABLE permissions (
		code TEXT NOT NULL PRIMARY KEY,
		description TEXT NOT NULL
	  )
	''');
    legacy.execute('''
	  CREATE TABLE customers (
		id TEXT NOT NULL PRIMARY KEY,
		organization_id TEXT NOT NULL,
		name TEXT NOT NULL,
		phone TEXT,
		email TEXT,
		address TEXT,
		is_active INTEGER NOT NULL DEFAULT 1,
		created_at TEXT NOT NULL,
		updated_at TEXT NOT NULL,
		deleted_at TEXT,
		version INTEGER NOT NULL DEFAULT 1
	  )
	''');
    legacy.execute('''
	  INSERT INTO customers (
		id, organization_id, name, created_at, updated_at
	  ) VALUES ('legacy-customer', 'legacy-org', 'Legacy Customer', '2026-01-01', '2026-01-01')
	''');
    legacy.execute('PRAGMA user_version = 20');
    legacy.close();

    final database = AppDatabase.forTesting(NativeDatabase(file));
    addTearDown(database.close);
    final customer = await database.customSelect(
      'SELECT credit_limit_minor FROM customers WHERE id = ?',
      variables: [Variable.withString('legacy-customer')],
    ).getSingle();

    expect(customer.read<int>('credit_limit_minor'), 0);
  });
}
