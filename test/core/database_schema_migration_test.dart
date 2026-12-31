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
    legacy.execute('''
	  CREATE TABLE product_variants (
		id TEXT NOT NULL PRIMARY KEY,
		organization_id TEXT NOT NULL,
		product_id TEXT NOT NULL,
		name TEXT,
		sku TEXT NOT NULL,
		cost_price_minor INTEGER NOT NULL DEFAULT 0,
		selling_price_minor INTEGER NOT NULL DEFAULT 0,
		wholesale_price_minor INTEGER,
		low_stock_threshold INTEGER NOT NULL DEFAULT 5,
		is_active INTEGER NOT NULL DEFAULT 1,
		created_at TEXT NOT NULL,
		updated_at TEXT NOT NULL,
		deleted_at TEXT,
		version INTEGER NOT NULL DEFAULT 1
	  )
	''');
    legacy
        .execute('''CREATE TABLE sale_items (id TEXT NOT NULL PRIMARY KEY)''');
    legacy.execute('CREATE TABLE sale_returns (id TEXT NOT NULL PRIMARY KEY)');
    legacy.execute(
      'CREATE TABLE customer_transactions (id TEXT NOT NULL PRIMARY KEY)',
    );
    legacy.execute(
      'CREATE TABLE financial_transactions (id TEXT NOT NULL PRIMARY KEY)',
    );
    legacy.execute('''
	  CREATE TABLE stock_adjustments (
		id TEXT NOT NULL PRIMARY KEY,
		reason TEXT,
		note TEXT
	  )
	''');
    legacy.execute('''
	  CREATE TABLE stock_movements (
		id TEXT NOT NULL PRIMARY KEY,
		reason TEXT,
		note TEXT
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
    legacy.execute('DROP TABLE IF EXISTS backup_metadata');
    // Remove Phase D (v26) and Phase C (v25) objects that were created with the
    // current schema so this fixture reflects a real v22 database.
    legacy.execute('ALTER TABLE expenses DROP COLUMN attachment_path');
    for (final table in [
      'stock_count_lines',
      'stock_count_sheets',
      'price_list_items',
      'price_lists',
      'promotion_tiers',
      'promotions',
    ]) {
      legacy.execute('DROP TABLE IF EXISTS $table');
    }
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
      'ALTER TABLE product_variants DROP COLUMN has_expiry',
      'ALTER TABLE product_variants DROP COLUMN expiry_date',
      'ALTER TABLE sale_items DROP COLUMN promotion_id',
      'ALTER TABLE sale_items DROP COLUMN promotion_saving_minor',
      'ALTER TABLE sales DROP COLUMN price_list_id',
      'ALTER TABLE stock_adjustments DROP COLUMN reason_code',
      'ALTER TABLE stock_movements DROP COLUMN reason_code',
    ]) {
      legacy.execute(statement);
    }
    for (final code in [
      'manage_shifts',
      'void_sales',
      'view_audit_logs',
      'manage_promotions',
      'manage_price_lists',
      'manage_stock_counts',
    ]) {
      legacy.execute(
        'DELETE FROM role_permissions WHERE permission_code = ?',
        [code],
      );
      legacy.execute('DELETE FROM permissions WHERE code = ?', [code]);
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
        ['cash_shifts', 'drawer_operations', 'organization_settings'],
      ),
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
          ..where(
            (row) => row.code.isIn([
              'manage_shifts',
              'void_sales',
              'view_audit_logs',
            ]),
          ))
        .get();
    expect(phaseAPermissions, hasLength(3));

    final phaseCTables = await migrated
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'table'",
        )
        .get();
    expect(
      phaseCTables.map((row) => row.read<String>('name')),
      containsAll([
        'promotions',
        'promotion_tiers',
        'price_lists',
        'price_list_items',
        'stock_count_sheets',
        'stock_count_lines',
      ]),
    );
    for (final tableAndColumn in [
      ('product_variants', 'has_expiry'),
      ('product_variants', 'expiry_date'),
      ('sale_items', 'promotion_id'),
      ('sale_items', 'promotion_saving_minor'),
      ('sales', 'price_list_id'),
      ('stock_adjustments', 'reason_code'),
      ('stock_movements', 'reason_code'),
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
    final phaseCPermissions = await (migrated.select(migrated.permissions)
          ..where(
            (row) => row.code.isIn([
              'manage_promotions',
              'manage_price_lists',
              'manage_stock_counts',
            ]),
          ))
        .get();
    expect(phaseCPermissions, hasLength(3));
  });

  test('schema v24 migration adds Phase C objects and backfills settings',
      () async {
    final directory =
        await Directory.systemTemp.createTemp('zaymax-v25-migration-');
    addTearDown(() => directory.delete(recursive: true));
    final file = File('${directory.path}\\legacy.sqlite');
    final current = AppDatabase.forTesting(NativeDatabase(file));
    await current.customSelect('SELECT 1').get();
    await current.close();

    final legacy = sqlite3.open(file.path);
    legacy.execute('DROP TABLE IF EXISTS backup_metadata');
    legacy.execute('ALTER TABLE expenses DROP COLUMN attachment_path');
    for (final table in [
      'stock_count_lines',
      'stock_count_sheets',
      'price_list_items',
      'price_lists',
      'promotion_tiers',
      'promotions',
    ]) {
      legacy.execute('DROP TABLE IF EXISTS $table');
    }
    for (final statement in [
      'ALTER TABLE product_variants DROP COLUMN has_expiry',
      'ALTER TABLE product_variants DROP COLUMN expiry_date',
      'ALTER TABLE sale_items DROP COLUMN promotion_id',
      'ALTER TABLE sale_items DROP COLUMN promotion_saving_minor',
      'ALTER TABLE sales DROP COLUMN price_list_id',
      'ALTER TABLE stock_adjustments DROP COLUMN reason_code',
      'ALTER TABLE stock_movements DROP COLUMN reason_code',
    ]) {
      legacy.execute(statement);
    }
    legacy.execute('''
      INSERT INTO stock_adjustments (
        id, organization_id, branch_id, reason, note, created_by, created_at
      ) VALUES (
        'legacy-adjustment', 'legacy-org', 'legacy-branch', 'Damaged box',
        NULL, NULL, '2026-01-01T00:00:00.000'
      )
    ''');
    legacy.execute('''
      INSERT INTO stock_adjustments (
        id, organization_id, branch_id, reason, note, created_by, created_at
      ) VALUES (
        'legacy-adjustment-2', 'legacy-org', 'legacy-branch', 'Spoilage',
        'Kept note', NULL, '2026-01-01T00:00:00.000'
      )
    ''');
    legacy.execute('''
      INSERT INTO stock_movements (
        id, organization_id, branch_id, product_variant_id, movement_type,
        quantity_delta, quantity_after, reason, note, created_at
      ) VALUES (
        'legacy-movement', 'legacy-org', 'legacy-branch', 'legacy-variant',
        'adjustment_decrease', -1, 4, 'Spillage', NULL,
        '2026-01-01T00:00:00.000'
      )
    ''');
    legacy.execute(
      'INSERT INTO organizations (id, name, owner_user_id, created_at, '
      "updated_at) VALUES ('legacy-org', 'Legacy Org', 'legacy-owner', "
      "'2026-01-01T00:00:00.000', '2026-01-01T00:00:00.000')",
    );
    for (final entry in [
      ('role-branch-manager', 'Branch Manager'),
      ('role-inventory-staff', 'Inventory Staff'),
    ]) {
      legacy.execute(
        'INSERT INTO roles (id, organization_id, name, is_system, created_at) '
        'VALUES (?, ?, ?, 1, ?)',
        [entry.$1, 'legacy-org', entry.$2, '2026-01-01T00:00:00.000'],
      );
    }
    legacy.execute('PRAGMA user_version = 24');
    legacy.close();

    final migrated = AppDatabase.forTesting(NativeDatabase(file));
    addTearDown(migrated.close);
    final tables = await migrated
        .customSelect("SELECT name FROM sqlite_master WHERE type = 'table'")
        .get();
    expect(
      tables.map((row) => row.read<String>('name')),
      containsAll([
        'promotions',
        'promotion_tiers',
        'price_lists',
        'price_list_items',
        'stock_count_sheets',
        'stock_count_lines',
      ]),
    );
    for (final tableAndColumn in [
      ('product_variants', 'has_expiry'),
      ('product_variants', 'expiry_date'),
      ('sale_items', 'promotion_id'),
      ('sale_items', 'promotion_saving_minor'),
      ('sales', 'price_list_id'),
      ('stock_adjustments', 'reason_code'),
      ('stock_movements', 'reason_code'),
    ]) {
      final columns = await migrated
          .customSelect('PRAGMA table_info(${tableAndColumn.$1})')
          .get();
      expect(
        columns.map((row) => row.read<String>('name')),
        contains(tableAndColumn.$2),
      );
    }
    final adjustment = await migrated.customSelect(
      'SELECT reason_code, note FROM stock_adjustments WHERE id = ?',
      variables: [Variable.withString('legacy-adjustment')],
    ).getSingle();
    expect(adjustment.read<String>('reason_code'), 'other');
    expect(adjustment.read<String?>('note'), 'Damaged box');
    final adjustmentWithNote = await migrated.customSelect(
      'SELECT note FROM stock_adjustments WHERE id = ?',
      variables: [Variable.withString('legacy-adjustment-2')],
    ).getSingle();
    expect(adjustmentWithNote.read<String?>('note'), 'Kept note');
    final movement = await migrated.customSelect(
      'SELECT reason_code, note FROM stock_movements WHERE id = ?',
      variables: [Variable.withString('legacy-movement')],
    ).getSingle();
    expect(movement.read<String>('reason_code'), 'other');
    expect(movement.read<String?>('note'), 'Spillage');

    final rolePermissions = await migrated
        .customSelect(
          'SELECT role_id, permission_code FROM role_permissions',
        )
        .get();
    final pairs = {
      for (final row in rolePermissions)
        '${row.read<String>('role_id')}:${row.read<String>('permission_code')}',
    };
    expect(pairs, contains('role-branch-manager:manage_promotions'));
    expect(pairs, contains('role-branch-manager:manage_price_lists'));
    expect(pairs, contains('role-branch-manager:manage_stock_counts'));
    expect(pairs, contains('role-inventory-staff:manage_stock_counts'));
  });

  test('schema v25 migration adds attachment path and backup metadata',
      () async {
    final directory =
        await Directory.systemTemp.createTemp('zaymax-v26-migration-');
    addTearDown(() => directory.delete(recursive: true));
    final file = File('${directory.path}\\legacy.sqlite');
    final current = AppDatabase.forTesting(NativeDatabase(file));
    await current.customSelect('SELECT 1').get();
    await current.close();

    final legacy = sqlite3.open(file.path);
    legacy.execute('DROP TABLE IF EXISTS backup_metadata');
    legacy.execute('ALTER TABLE expenses DROP COLUMN attachment_path');
    legacy.execute('''
      INSERT INTO organizations (id, name, owner_user_id, created_at, updated_at)
      VALUES ('legacy-org', 'Legacy Org', 'legacy-user',
              '2026-01-01T00:00:00.000', '2026-01-01T00:00:00.000')
    ''');
    legacy.execute('''
      INSERT INTO users (
        id, username, display_name, password_hash, created_at, updated_at
      ) VALUES ('legacy-user', 'legacy', 'Legacy User', 'hash',
                '2026-01-01T00:00:00.000', '2026-01-01T00:00:00.000')
    ''');
    legacy.execute('''
      INSERT INTO branches (id, organization_id, name, created_at, updated_at)
      VALUES ('legacy-branch', 'legacy-org', 'Main',
              '2026-01-01T00:00:00.000', '2026-01-01T00:00:00.000')
    ''');
    legacy.execute('''
      INSERT INTO expense_categories (id, organization_id, name, created_at,
                                      updated_at)
      VALUES ('legacy-cat', 'legacy-org', 'Rent',
              '2026-01-01T00:00:00.000', '2026-01-01T00:00:00.000')
    ''');
    legacy.execute('''
      INSERT INTO expenses (
        id, organization_id, branch_id, category_id, description,
        amount_minor, idempotency_key, created_by, incurred_at, created_at,
        updated_at
      ) VALUES (
        'legacy-expense', 'legacy-org', 'legacy-branch', 'legacy-cat',
        'January rent', 50000, 'expense-key', 'legacy-user',
        '2026-01-01T00:00:00.000', '2026-01-01T00:00:00.000',
        '2026-01-01T00:00:00.000'
      )
    ''');
    legacy.execute('PRAGMA user_version = 25');
    legacy.close();

    final migrated = AppDatabase.forTesting(NativeDatabase(file));
    addTearDown(migrated.close);
    final tables = await migrated
        .customSelect("SELECT name FROM sqlite_master WHERE type = 'table'")
        .get();
    expect(
      tables.map((row) => row.read<String>('name')),
      contains('backup_metadata'),
    );
    final columns =
        await migrated.customSelect('PRAGMA table_info(expenses)').get();
    expect(
      columns.map((row) => row.read<String>('name')),
      contains('attachment_path'),
    );
    final expense = await migrated.customSelect(
      'SELECT description, attachment_path FROM expenses WHERE id = ?',
      variables: [Variable.withString('legacy-expense')],
    ).getSingle();
    expect(expense.read<String>('description'), 'January rent');
    expect(expense.read<String?>('attachment_path'), null);
    final indexes = await migrated
        .customSelect('PRAGMA index_list("backup_metadata")')
        .get();
    expect(
      indexes.map((row) => row.read<String>('name')),
      contains('idx_backup_metadata_updated'),
    );
  });

  test('full chain v22 to v26 preserves seeded data', () async {
    final directory =
        await Directory.systemTemp.createTemp('zaymax-v22-v26-chain-');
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
    legacy.execute('DROP TABLE IF EXISTS drawer_operations');
    legacy.execute('DROP TABLE IF EXISTS cash_shifts');
    legacy.execute('DROP TABLE IF EXISTS organization_settings');
    legacy.execute('DROP TABLE IF EXISTS backup_metadata');
    for (final table in [
      'stock_count_lines',
      'stock_count_sheets',
      'price_list_items',
      'price_lists',
      'promotion_tiers',
      'promotions',
    ]) {
      legacy.execute('DROP TABLE IF EXISTS $table');
    }
    for (final statement in [
      'ALTER TABLE expenses DROP COLUMN attachment_path',
      'ALTER TABLE users DROP COLUMN locked_until',
      'ALTER TABLE users DROP COLUMN failed_login_count',
      'ALTER TABLE sales DROP COLUMN voided_at',
      'ALTER TABLE sales DROP COLUMN voided_by',
      'ALTER TABLE sales DROP COLUMN void_reason',
      'ALTER TABLE sales DROP COLUMN shift_id',
      'ALTER TABLE sale_returns DROP COLUMN shift_id',
      'ALTER TABLE customer_transactions DROP COLUMN shift_id',
      'ALTER TABLE financial_transactions DROP COLUMN shift_id',
      'ALTER TABLE product_variants DROP COLUMN has_expiry',
      'ALTER TABLE product_variants DROP COLUMN expiry_date',
      'ALTER TABLE sale_items DROP COLUMN promotion_id',
      'ALTER TABLE sale_items DROP COLUMN promotion_saving_minor',
      'ALTER TABLE sales DROP COLUMN price_list_id',
      'ALTER TABLE stock_adjustments DROP COLUMN reason_code',
      'ALTER TABLE stock_movements DROP COLUMN reason_code',
    ]) {
      legacy.execute(statement);
    }
    for (final code in [
      'manage_shifts',
      'void_sales',
      'view_audit_logs',
      'manage_promotions',
      'manage_price_lists',
      'manage_stock_counts',
    ]) {
      legacy.execute(
        'DELETE FROM role_permissions WHERE permission_code = ?',
        [code],
      );
      legacy.execute('DELETE FROM permissions WHERE code = ?', [code]);
    }
    legacy.execute('''
      INSERT INTO users (
        id, username, display_name, password_hash, created_at, updated_at
      ) VALUES ('legacy-user', 'legacy', 'Legacy User', 'hash',
                '2026-01-01T00:00:00.000', '2026-01-01T00:00:00.000')
    ''');
    legacy.execute('''
      INSERT INTO organizations (
        id, name, owner_user_id, created_at, updated_at
      ) VALUES ('legacy-org', 'Legacy Org', 'legacy-user',
                '2026-01-01T00:00:00.000', '2026-01-01T00:00:00.000')
    ''');
    legacy.execute('''
      INSERT INTO branches (id, organization_id, name, is_main, created_at,
                            updated_at)
      VALUES ('legacy-branch', 'legacy-org', 'Main', 1,
              '2026-01-01T00:00:00.000', '2026-01-01T00:00:00.000')
    ''');
    legacy.execute('''
      INSERT INTO customers (
        id, organization_id, name, is_active, created_at, updated_at
      ) VALUES ('legacy-customer', 'legacy-org', 'Daw Hla', 1,
                '2026-01-01T00:00:00.000', '2026-01-01T00:00:00.000')
    ''');
    legacy.execute('''
      INSERT INTO product_variants (
        id, organization_id, product_id, name, sku, cost_price_minor,
        selling_price_minor, low_stock_threshold, is_active, created_at,
        updated_at
      ) VALUES ('legacy-variant', 'legacy-org', 'legacy-product', 'Default',
                'SKU-1', 1000, 1500, 5, 1, '2026-01-01T00:00:00.000',
                '2026-01-01T00:00:00.000')
    ''');
    legacy.execute('''
      INSERT INTO stock_adjustments (
        id, organization_id, branch_id, reason, note, created_at
      ) VALUES ('legacy-adjustment', 'legacy-org', 'legacy-branch',
                'Breakage', NULL, '2026-01-01T00:00:00.000')
    ''');
    legacy.execute('''
      INSERT INTO expense_categories (
        id, organization_id, name, is_active, created_at, updated_at
      ) VALUES ('legacy-cat', 'legacy-org', 'Utilities', 1,
                '2026-01-01T00:00:00.000', '2026-01-01T00:00:00.000')
    ''');
    legacy.execute('''
      INSERT INTO expenses (
        id, organization_id, branch_id, category_id, description,
        amount_minor, idempotency_key, created_by, incurred_at, created_at,
        updated_at
      ) VALUES (
        'legacy-expense', 'legacy-org', 'legacy-branch', 'legacy-cat',
        'Power bill', 25000, 'legacy-expense-key', 'legacy-user',
        '2026-01-01T00:00:00.000', '2026-01-01T00:00:00.000',
        '2026-01-01T00:00:00.000'
      )
    ''');
    legacy.execute('PRAGMA user_version = 22');
    legacy.close();

    final migrated = AppDatabase.forTesting(NativeDatabase(file));
    addTearDown(migrated.close);
    final customer = await migrated.customSelect(
      'SELECT name, credit_limit_minor FROM customers WHERE id = ?',
      variables: [Variable.withString('legacy-customer')],
    ).getSingle();
    expect(customer.read<String>('name'), 'Daw Hla');
    expect(customer.read<int>('credit_limit_minor'), 0);

    final expense = await migrated.customSelect(
      'SELECT description, attachment_path FROM expenses WHERE id = ?',
      variables: [Variable.withString('legacy-expense')],
    ).getSingle();
    expect(expense.read<String>('description'), 'Power bill');
    expect(expense.read<String?>('attachment_path'), null);

    final adjustment = await migrated.customSelect(
      'SELECT reason_code, note FROM stock_adjustments WHERE id = ?',
      variables: [Variable.withString('legacy-adjustment')],
    ).getSingle();
    expect(adjustment.read<String>('reason_code'), 'other');
    expect(adjustment.read<String?>('note'), 'Breakage');

    final version =
        await migrated.customSelect('PRAGMA user_version').getSingle();
    expect(version.data.values.first, 26);

    final tables = await migrated
        .customSelect("SELECT name FROM sqlite_master WHERE type = 'table'")
        .get();
    expect(
      tables.map((row) => row.read<String>('name')),
      containsAll([
        'cash_shifts',
        'organization_settings',
        'promotions',
        'stock_count_sheets',
        'backup_metadata',
      ]),
    );
  });
}
