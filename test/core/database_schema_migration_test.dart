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
	  CREATE TABLE users (
		id TEXT NOT NULL PRIMARY KEY,
		username TEXT NOT NULL,
		display_name TEXT NOT NULL,
		password_hash TEXT NOT NULL,
		is_active INTEGER NOT NULL DEFAULT 1,
		created_at TEXT NOT NULL,
		updated_at TEXT NOT NULL,
		deleted_at TEXT,
		version INTEGER NOT NULL DEFAULT 1
	  )
	''');
    legacy.execute('''
	  CREATE TABLE organizations (id TEXT NOT NULL PRIMARY KEY)
	''');
    legacy.execute('''
	  CREATE TABLE branches (id TEXT NOT NULL PRIMARY KEY)
	''');
    legacy.execute('''
	  CREATE TABLE roles (
		id TEXT NOT NULL PRIMARY KEY,
		name TEXT NOT NULL,
		is_system INTEGER NOT NULL DEFAULT 1
	  )
	''');
    legacy.execute('''
	  CREATE TABLE role_permissions (
		role_id TEXT NOT NULL,
		permission_code TEXT NOT NULL,
		PRIMARY KEY (role_id, permission_code)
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
	  CREATE TABLE sales (
		id TEXT NOT NULL PRIMARY KEY,
		organization_id TEXT NOT NULL,
		branch_id TEXT NOT NULL,
		created_by TEXT,
		completed_at TEXT NOT NULL
	  )
	''');
    legacy.execute('CREATE TABLE sale_returns (id TEXT NOT NULL PRIMARY KEY)');
    legacy.execute(
        'CREATE TABLE customer_transactions (id TEXT NOT NULL PRIMARY KEY)');
    legacy.execute(
        'CREATE TABLE financial_transactions (id TEXT NOT NULL PRIMARY KEY)');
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

  test('schema v22 migration adds Phase A tables and columns', () async {
    final directory =
        await Directory.systemTemp.createTemp('zaymax-v23-migration-');
    addTearDown(() => directory.delete(recursive: true));
    final file = File('${directory.path}\\legacy.sqlite');
    final current = AppDatabase.forTesting(NativeDatabase(file));
    await current.customSelect('SELECT 1').get();
    await current.close();

    final legacy = sqlite3.open(file.path);
    for (final index in [
      'idx_cash_shifts_open_per_cashier',
      'idx_cash_shifts_org_opened',
      'idx_drawer_operations_shift',
      'idx_sales_shift',
      'idx_sale_returns_shift',
      'idx_customer_transactions_shift',
      'idx_financial_transactions_shift',
    ]) {
      legacy.execute('DROP INDEX IF EXISTS $index');
    }
    legacy.execute('DROP TABLE drawer_operations');
    legacy.execute('DROP TABLE cash_shifts');
    legacy.execute('DROP TABLE organization_settings');
    for (final statement in [
      'ALTER TABLE users DROP COLUMN locked_until',
      'ALTER TABLE users DROP COLUMN failed_login_count',
      'ALTER TABLE sales DROP COLUMN voided_at',
      'ALTER TABLE sales DROP COLUMN voided_by',
      'ALTER TABLE sales DROP COLUMN void_reason',
      'ALTER TABLE sales DROP COLUMN shift_id',
      'ALTER TABLE sale_returns DROP COLUMN shift_id',
      'ALTER TABLE customer_transactions DROP COLUMN shift_id',
      'ALTER TABLE financial_transactions DROP COLUMN shift_id',
    ]) {
      legacy.execute(statement);
    }
    legacy.execute('PRAGMA user_version = 22');
    legacy.close();

    final migrated = AppDatabase.forTesting(NativeDatabase(file));
    addTearDown(migrated.close);
    final tables = await migrated
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'table'",
        )
        .get();
    expect(
      tables.map((row) => row.read<String>('name')),
      containsAll(
          ['cash_shifts', 'drawer_operations', 'organization_settings']),
    );

    for (final tableAndColumn in [
      ('users', 'failed_login_count'),
      ('users', 'locked_until'),
      ('sales', 'shift_id'),
      ('sales', 'void_reason'),
      ('sales', 'voided_by'),
      ('sales', 'voided_at'),
      ('sale_returns', 'shift_id'),
      ('customer_transactions', 'shift_id'),
      ('financial_transactions', 'shift_id'),
    ]) {
      final columns = await migrated
          .customSelect(
            'PRAGMA table_info(${tableAndColumn.$1})',
          )
          .get();
      expect(
        columns.map((row) => row.read<String>('name')),
        contains(tableAndColumn.$2),
      );
    }

    final phaseAPermissions = await (migrated.select(migrated.permissions)
          ..where((row) => row.code.isIn([
                'manage_shifts',
                'void_sales',
                'view_audit_logs',
              ])))
        .get();
    expect(phaseAPermissions, hasLength(3));
  });
}
