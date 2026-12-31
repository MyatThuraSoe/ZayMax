import 'package:drift/drift.dart';

import '../../app/config/app_config.dart';
import '../logging/app_logger.dart';
import '../permissions/permissions.dart';
import 'connection/open_connection.dart';
import 'tables/audit_tables.dart';
import 'tables/backup_tables.dart';
import 'tables/finance_tables.dart';
import 'tables/identity_tables.dart';
import 'tables/inventory_tables.dart';
import 'tables/order_tables.dart';
import 'tables/product_tables.dart';
import 'tables/purchase_tables.dart';
import 'tables/return_tables.dart';
import 'tables/sales_tables.dart';
import 'tables/shift_tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    AuditEvents,
    AppSettings,
    OrganizationSettings,
    CashShifts,
    DrawerOperations,
    Users,
    Organizations,
    Branches,
    Memberships,
    Permissions,
    Roles,
    RolePermissions,
    MemberRoles,
    MemberBranches,
    Categories,
    Brands,
    Units,
    Products,
    ProductVariants,
    Barcodes,
    ProductPriceChanges,
    PriceHistories,
    Promotions,
    PromotionTiers,
    PriceLists,
    PriceListItems,
    InventoryLevels,
    StockMovements,
    StockAdjustments,
    StockAdjustmentItems,
    StockTransfers,
    StockTransferItems,
    StockCountSheets,
    StockCountLines,
    Customers,
    Sales,
    SaleItems,
    SalePayments,
    SaleDiscounts,
    Suppliers,
    Purchases,
    PurchaseItems,
    PurchasePayments,
    PurchaseReceiptEvents,
    SupplierReturns,
    SupplierReturnItems,
    SaleReturns,
    SaleReturnItems,
    Refunds,
    CustomerTransactions,
    Orders,
    OrderItems,
    Deliveries,
    DeliveryItems,
    ExpenseCategories,
    Expenses,
    FinancialTransactions,
    AccountingAccounts,
    AccountingJournalEntries,
    MonthlyAccountingClosures,
    BackupMetadata,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(openConnection());
  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => AppConfig.databaseSchemaVersion;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (migrator) async {
          await migrator.createAll();
          await _createSyncOutbox();
          await _createAuditEventGuards();
          await _createActiveBarcodeIndex();
          await _createPerformanceIndexes();
          await _createShiftIndexes();
          await _createPhaseCIndexes();
          await _createPhaseDIndexes();
        },
        onUpgrade: (migrator, from, to) async {
          AppLogger.info('Migrating database from v$from to v$to');
          if (from < 2) {
            await migrator.createTable(users);
            await migrator.createTable(organizations);
            await migrator.createTable(branches);
            await migrator.createTable(memberships);
            await migrator.createTable(permissions);
            await migrator.createTable(roles);
            await migrator.createTable(rolePermissions);
            await migrator.createTable(memberRoles);
            await migrator.createTable(memberBranches);
          }
          if (from < 3) {
            await migrator.createTable(categories);
            await migrator.createTable(brands);
            await migrator.createTable(units);
            await migrator.createTable(products);
            await migrator.createTable(productVariants);
            await migrator.createTable(barcodes);
          }
          if (from < 4) {
            await migrator.createTable(inventoryLevels);
            await migrator.createTable(stockMovements);
            await migrator.createTable(stockAdjustments);
            await migrator.createTable(stockAdjustmentItems);
            await migrator.createTable(stockTransfers);
            await migrator.createTable(stockTransferItems);
          }
          if (from < 5) {
            await migrator.createTable(customers);
            await migrator.createTable(sales);
            await migrator.createTable(saleItems);
            await migrator.createTable(salePayments);
            await migrator.createTable(saleDiscounts);
          }
          if (from < 6) {
            await migrator.createTable(suppliers);
            await migrator.createTable(purchases);
            await migrator.createTable(purchaseItems);
            await migrator.createTable(purchasePayments);
            await migrator.createTable(supplierReturns);
            await migrator.createTable(supplierReturnItems);
            await migrator.createTable(saleReturns);
            await migrator.createTable(saleReturnItems);
            await migrator.createTable(refunds);
          }
          if (from < 7) await applyViewInventoryBackfill();
          if (from < 8) {
            await migrator.createTable(customerTransactions);
            await migrator.createTable(orders);
            await migrator.createTable(orderItems);
            await migrator.createTable(deliveries);
            await migrator.createTable(deliveryItems);
            await applyPhase6PermissionBackfill();
          }
          if (from < 9) {
            await migrator.createTable(expenseCategories);
            await migrator.createTable(expenses);
            await migrator.createTable(financialTransactions);
            await applyPhase7PermissionBackfill();
          }
          if (from < 10) await _createSyncOutbox();
          if (from < 11) {
            await customStatement(
              'ALTER TABLE supplier_returns ADD COLUMN '
              'reimbursement_minor INTEGER NOT NULL DEFAULT 0',
            );
            await customStatement(
              'ALTER TABLE supplier_returns ADD COLUMN '
              "settlement_type TEXT NOT NULL DEFAULT 'none'",
            );
          }
          if (from < 12) {
            await migrator.createTable(productPriceChanges);
            await migrator.createTable(accountingAccounts);
            await migrator.createTable(accountingJournalEntries);
            await migrator.createTable(monthlyAccountingClosures);
          }
          if (from < 13) {
            await customStatement(
              'ALTER TABLE purchase_payments ADD COLUMN '
              'idempotency_key TEXT',
            );
            await customStatement(
              'CREATE UNIQUE INDEX IF NOT EXISTS '
              'purchase_payments_idempotency_key '
              'ON purchase_payments(idempotency_key)',
            );
            await migrator.createTable(purchaseReceiptEvents);
            await customStatement('''
INSERT INTO purchase_receipt_events (
  id, organization_id, branch_id, purchase_id, purchase_item_id,
  quantity, amount_minor, idempotency_key, occurred_at, created_at
)
SELECT
  lower(hex(randomblob(16))),
  p.organization_id,
  p.branch_id,
  p.id,
  pi.id,
  pi.quantity_received,
  pi.quantity_received * pi.unit_cost_minor,
  'legacy:' || p.id || ':' || pi.id,
  p.received_at,
  p.received_at
FROM purchases p
JOIN purchase_items pi ON pi.purchase_id = p.id
WHERE p.received_at IS NOT NULL
  AND pi.quantity_received > 0
''');
            await applyAccountingPermissionBackfill();
          }
          if (from < 14) {
            await customStatement(
              "ALTER TABLE organizations ADD COLUMN "
              "shop_type TEXT NOT NULL DEFAULT 'OTHER'",
            );
            await customStatement(
              'ALTER TABLE organizations ADD COLUMN address TEXT',
            );
            await customStatement(
              'ALTER TABLE organizations ADD COLUMN phone TEXT',
            );
            await customStatement(
              'ALTER TABLE organizations ADD COLUMN email TEXT',
            );
            await customStatement(
              'ALTER TABLE organizations ADD COLUMN '
              'tax_percentage_basis_points INTEGER NOT NULL DEFAULT 0',
            );
            await customStatement(
              'ALTER TABLE organizations ADD COLUMN '
              'discount_enabled INTEGER NOT NULL DEFAULT 0',
            );
            await customStatement(
              "ALTER TABLE organizations ADD COLUMN "
              "discount_type TEXT NOT NULL DEFAULT 'PERCENTAGE'",
            );
            await customStatement(
              'ALTER TABLE organizations ADD COLUMN '
              'discount_value INTEGER NOT NULL DEFAULT 0',
            );
            await customStatement(
              'ALTER TABLE organizations ADD COLUMN logo_path TEXT',
            );
          }
          if (from < 15) {
            await applySaleItemDiscountBackfill();
            await customStatement('''
UPDATE barcodes
SET deleted_at = COALESCE(deleted_at, created_at)
WHERE id IN (
  SELECT id FROM (
    SELECT id,
           ROW_NUMBER() OVER (
             PARTITION BY organization_id, code
             ORDER BY created_at, id
           ) AS duplicate_rank
    FROM barcodes
    WHERE deleted_at IS NULL
  )
  WHERE duplicate_rank > 1
)
''');
            await _createActiveBarcodeIndex();
            await customStatement(
              'ALTER TABLE monthly_accounting_closures '
              'ADD COLUMN reopened_by TEXT REFERENCES users(id)',
            );
            await customStatement(
              'ALTER TABLE monthly_accounting_closures ADD COLUMN reopened_at TEXT',
            );
          }
          if (from < 16) {
            await customStatement(
              'ALTER TABLE users ADD COLUMN recovery_hash TEXT',
            );
          }
          if (from < 17) {
            await customStatement(
              'ALTER TABLE users ADD COLUMN quick_pin_hash TEXT',
            );
          }
          if (from < 18) await _createPerformanceIndexes();
          if (from < 19) {
            await customStatement(
              'ALTER TABLE sales ADD COLUMN tax_minor '
              'INTEGER NOT NULL DEFAULT 0',
            );
          }
          if (from < 20) {
            await customStatement(
              'ALTER TABLE sale_returns ADD COLUMN tax_refund_minor '
              'INTEGER NOT NULL DEFAULT 0',
            );
          }
          if (from >= 5 && from < 21) {
            await customStatement(
              'ALTER TABLE customers ADD COLUMN credit_limit_minor '
              'INTEGER NOT NULL DEFAULT 0',
            );
          }
          if (from < 22) {
            await migrator.createTable(auditEvents);
            await _createAuditEventGuards();
          }
          if (from < 23) {
            await migrator.createTable(cashShifts);
            await migrator.createTable(drawerOperations);
            await migrator.createTable(organizationSettings);
            await customStatement(
              'ALTER TABLE users ADD COLUMN '
              'failed_login_count INTEGER NOT NULL DEFAULT 0',
            );
            await customStatement(
              'ALTER TABLE users ADD COLUMN locked_until TEXT',
            );
            await customStatement(
              'ALTER TABLE sales ADD COLUMN '
              'shift_id TEXT REFERENCES cash_shifts(id)',
            );
            await customStatement(
              'ALTER TABLE sales ADD COLUMN void_reason TEXT',
            );
            await customStatement(
              'ALTER TABLE sales ADD COLUMN '
              'voided_by TEXT REFERENCES users(id)',
            );
            await customStatement(
              'ALTER TABLE sales ADD COLUMN voided_at TEXT',
            );
            await customStatement(
              'ALTER TABLE sale_returns ADD COLUMN '
              'shift_id TEXT REFERENCES cash_shifts(id)',
            );
            await customStatement(
              'ALTER TABLE customer_transactions ADD COLUMN '
              'shift_id TEXT REFERENCES cash_shifts(id)',
            );
            await customStatement(
              'ALTER TABLE financial_transactions ADD COLUMN '
              'shift_id TEXT REFERENCES cash_shifts(id)',
            );
            await _createShiftIndexes();
            await applyPhaseAPermissionBackfill();
          }
          if (from < 24) {
            await migrator.createTable(priceHistories);
            // Backfill price history from current prices
            await customStatement('''
INSERT INTO price_histories (
  id, organization_id, variant_id, field, old_minor, new_minor,
  changed_by, changed_at, created_at, updated_at
)
SELECT
  lower(hex(randomblob(16))),
  pv.organization_id,
  pv.id,
  'selling',
  pv.selling_price_minor,
  pv.selling_price_minor,
  (SELECT id FROM users LIMIT 1),
  pv.created_at,
  pv.created_at,
  pv.created_at
FROM product_variants pv
WHERE pv.deleted_at IS NULL;
''');
            await customStatement('''
INSERT INTO price_histories (
  id, organization_id, variant_id, field, old_minor, new_minor,
  changed_by, changed_at, created_at, updated_at
)
SELECT
  lower(hex(randomblob(16))),
  pv.organization_id,
  pv.id,
  'cost',
  pv.cost_price_minor,
  pv.cost_price_minor,
  (SELECT id FROM users LIMIT 1),
  pv.created_at,
  pv.created_at,
  pv.created_at
FROM product_variants pv
WHERE pv.deleted_at IS NULL;
''');
            await customStatement('''
INSERT INTO price_histories (
  id, organization_id, variant_id, field, old_minor, new_minor,
  changed_by, changed_at, created_at, updated_at
)
SELECT
  lower(hex(randomblob(16))),
  pv.organization_id,
  pv.id,
  'wholesale',
  pv.wholesale_price_minor,
  pv.wholesale_price_minor,
  (SELECT id FROM users LIMIT 1),
  pv.created_at,
  pv.created_at,
  pv.created_at
FROM product_variants pv
WHERE pv.deleted_at IS NULL
  AND pv.wholesale_price_minor IS NOT NULL;
''');
          }
          if (from < 25) {
            await migrator.createTable(promotions);
            await migrator.createTable(promotionTiers);
            await migrator.createTable(priceLists);
            await migrator.createTable(priceListItems);
            await customStatement(
              'ALTER TABLE product_variants ADD COLUMN '
              'has_expiry INTEGER NOT NULL DEFAULT 0',
            );
            await customStatement(
              'ALTER TABLE product_variants ADD COLUMN expiry_date TEXT',
            );
            await customStatement(
              'ALTER TABLE sale_items ADD COLUMN promotion_id TEXT',
            );
            await customStatement(
              'ALTER TABLE sale_items ADD COLUMN promotion_saving_minor '
              'INTEGER NOT NULL DEFAULT 0',
            );
            await customStatement(
              'ALTER TABLE sales ADD COLUMN price_list_id TEXT',
            );
            await customStatement(
              'ALTER TABLE stock_adjustments ADD COLUMN reason_code '
              "TEXT NOT NULL DEFAULT 'other'",
            );
            await customStatement(
              'ALTER TABLE stock_movements ADD COLUMN reason_code '
              "TEXT NOT NULL DEFAULT 'other'",
            );
            await customStatement('''
UPDATE stock_adjustments
SET note = reason
WHERE (note IS NULL OR TRIM(note) = '')
  AND reason IS NOT NULL
  AND TRIM(reason) <> ''
''');
            await customStatement('''
UPDATE stock_movements
SET note = reason
WHERE (note IS NULL OR TRIM(note) = '')
  AND reason IS NOT NULL
  AND TRIM(reason) <> ''
''');
            await migrator.createTable(stockCountSheets);
            await migrator.createTable(stockCountLines);
            await _createPhaseCIndexes();
            await applyPhaseCPermissionBackfill();
          }
          if (from < 26) {
            await migrator.createTable(backupMetadata);
            final expenseTable = await customSelect(
              "SELECT name FROM sqlite_master WHERE type = 'table' "
              "AND name = 'expenses'",
            ).get();
            if (expenseTable.isNotEmpty) {
              await customStatement(
                'ALTER TABLE expenses ADD COLUMN attachment_path TEXT',
              );
              await customStatement(
                'CREATE INDEX IF NOT EXISTS idx_expenses_branch_incurred '
                'ON expenses(branch_id, incurred_at)',
              );
            }
            await customStatement(
              'CREATE INDEX IF NOT EXISTS idx_backup_metadata_updated '
              'ON backup_metadata(updated_at)',
            );
          }
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
          await _seedPermissionCatalog();
        },
      );

  Future<void> applyViewInventoryBackfill() async {
    await into(permissions).insertOnConflictUpdate(
      PermissionsCompanion.insert(
        code: ZxPermission.viewInventory.code,
        description: ZxPermission.viewInventory.label,
      ),
    );
    await _backfillRolePermissions(DefaultRoles.backfillV7);
  }

  Future<void> applyPhase6PermissionBackfill() async {
    for (final permission in [
      ZxPermission.manageOrders,
      ZxPermission.manageDeliveries,
    ]) {
      await into(permissions).insertOnConflictUpdate(
        PermissionsCompanion.insert(
          code: permission.code,
          description: permission.label,
        ),
      );
    }
    await _backfillRolePermissions(DefaultRoles.backfillV8);
  }

  Future<void> applyPhase7PermissionBackfill() async {
    for (final permission in [
      ZxPermission.manageExpenses,
      ZxPermission.viewAccounting,
    ]) {
      await into(permissions).insertOnConflictUpdate(
        PermissionsCompanion.insert(
          code: permission.code,
          description: permission.label,
        ),
      );
    }

    await _backfillRolePermissions(DefaultRoles.backfillV9);
  }

  Future<void> applyAccountingPermissionBackfill() async {
    await into(permissions).insertOnConflictUpdate(
      PermissionsCompanion.insert(
        code: ZxPermission.manageAccounting.code,
        description: ZxPermission.manageAccounting.label,
      ),
    );
    await _backfillRolePermissions(DefaultRoles.backfillV13);
  }

  Future<void> applyPhaseAPermissionBackfill() async {
    for (final permission in [
      ZxPermission.manageShifts,
      ZxPermission.voidSales,
      ZxPermission.viewAuditLogs,
    ]) {
      await into(permissions).insertOnConflictUpdate(
        PermissionsCompanion.insert(
          code: permission.code,
          description: permission.label,
        ),
      );
    }
    await _backfillRolePermissions(DefaultRoles.backfillV23);
  }

  Future<void> applyPhaseCPermissionBackfill() async {
    for (final permission in [
      ZxPermission.managePromotions,
      ZxPermission.managePriceLists,
      ZxPermission.manageStockCounts,
    ]) {
      await into(permissions).insertOnConflictUpdate(
        PermissionsCompanion.insert(
          code: permission.code,
          description: permission.label,
        ),
      );
    }
    await _backfillRolePermissions(DefaultRoles.backfillV25);
  }

  Future<void> requireAccountingPeriodOpen({
    required String organizationId,
    required DateTime occurredAt,
  }) async {
    final closure = await (select(monthlyAccountingClosures)
          ..where(
            (row) =>
                row.organizationId.equals(organizationId) &
                row.status.equals('closed') &
                row.periodStart.isSmallerOrEqualValue(occurredAt) &
                row.periodEnd.isBiggerThanValue(occurredAt),
          )
          ..limit(1))
        .getSingleOrNull();
    if (closure != null) {
      throw StateError('The accounting period is closed.');
    }
  }

  Future<void> applySaleItemDiscountBackfill() => customStatement('''
WITH discount_totals AS (
  SELECT sale_id, SUM(amount_minor) AS discount_minor
  FROM sale_discounts
  GROUP BY sale_id
), line_totals AS (
  SELECT item.id,
         item.sale_id,
         item.line_total_minor,
         discount.discount_minor,
         SUM(item.line_total_minor) OVER (PARTITION BY item.sale_id)
           AS subtotal_minor
  FROM sale_items item
  JOIN discount_totals discount ON discount.sale_id = item.sale_id
), shares AS (
  SELECT id,
         sale_id,
         discount_minor,
         (discount_minor * line_total_minor) / subtotal_minor AS base_discount,
         (discount_minor * line_total_minor) % subtotal_minor AS remainder
  FROM line_totals
  WHERE subtotal_minor > 0 AND discount_minor <= subtotal_minor
), ranked_shares AS (
  SELECT id,
         base_discount,
         discount_minor - SUM(base_discount) OVER (PARTITION BY sale_id)
           AS remaining_minor,
         ROW_NUMBER() OVER (
           PARTITION BY sale_id
           ORDER BY remainder DESC, id
         ) AS allocation_rank
  FROM shares
)
UPDATE sale_items
SET line_discount_minor = (
  SELECT base_discount +
         CASE WHEN allocation_rank <= remaining_minor THEN 1 ELSE 0 END
  FROM ranked_shares
  WHERE ranked_shares.id = sale_items.id
)
WHERE id IN (SELECT id FROM ranked_shares)
''');

  Future<void> _createAuditEventGuards() async {
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_audit_events_org_time '
      'ON audit_events(organization_id, occurred_at)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_audit_events_entity_time '
      'ON audit_events(entity_type, entity_id, occurred_at)',
    );
    await customStatement('''
CREATE TRIGGER IF NOT EXISTS audit_events_no_update
BEFORE UPDATE ON audit_events
BEGIN
  SELECT RAISE(ABORT, 'audit events are append-only');
END
''');
    await customStatement('''
CREATE TRIGGER IF NOT EXISTS audit_events_no_delete
BEFORE DELETE ON audit_events
BEGIN
  SELECT RAISE(ABORT, 'audit events are append-only');
END
''');
  }

  Future<void> _createActiveBarcodeIndex() => customStatement(
        'CREATE UNIQUE INDEX IF NOT EXISTS idx_barcodes_active_org_code '
        'ON barcodes(organization_id, code) WHERE deleted_at IS NULL',
      );

  Future<void> _createPerformanceIndexes() async {
    for (final statement in [
      'CREATE INDEX IF NOT EXISTS idx_sales_org_completed_at '
          'ON sales(organization_id, completed_at)',
      'CREATE INDEX IF NOT EXISTS idx_sale_items_sale_id '
          'ON sale_items(sale_id)',
      'CREATE INDEX IF NOT EXISTS idx_stock_movements_branch_variant_created '
          'ON stock_movements(branch_id, product_variant_id, created_at)',
      'CREATE INDEX IF NOT EXISTS idx_barcodes_code ON barcodes(code)',
      'CREATE INDEX IF NOT EXISTS idx_customer_transactions_customer '
          'ON customer_transactions(customer_id)',
      'CREATE INDEX IF NOT EXISTS idx_orders_customer ON orders(customer_id)',
      'CREATE INDEX IF NOT EXISTS idx_purchase_items_purchase '
          'ON purchase_items(purchase_id)',
      'CREATE INDEX IF NOT EXISTS idx_financial_transactions_org_occurred '
          'ON financial_transactions(organization_id, occurred_at)',
      'CREATE INDEX IF NOT EXISTS idx_sales_branch_completed_at '
          'ON sales(branch_id, completed_at)',
      'CREATE INDEX IF NOT EXISTS idx_sales_created_by_completed_at '
          'ON sales(created_by, completed_at)',
      'CREATE INDEX IF NOT EXISTS idx_sale_items_variant '
          'ON sale_items(product_variant_id)',
      'CREATE INDEX IF NOT EXISTS idx_stock_movements_variant_created '
          'ON stock_movements(product_variant_id, created_at)',
      'CREATE INDEX IF NOT EXISTS idx_financial_transactions_branch_occurred '
          'ON financial_transactions(branch_id, occurred_at)',
      'CREATE INDEX IF NOT EXISTS idx_purchases_supplier_created '
          'ON purchases(supplier_id, created_at)',
      'CREATE INDEX IF NOT EXISTS idx_customers_phone ON customers(phone)',
      'CREATE INDEX IF NOT EXISTS idx_price_histories_variant '
          'ON price_histories(variant_id, changed_at)',
      'CREATE INDEX IF NOT EXISTS idx_price_histories_org_variant '
          'ON price_histories(organization_id, variant_id)',
    ]) {
      await customStatement(statement);
    }
  }

  Future<void> _createPhaseCIndexes() async {
    for (final statement in [
      'CREATE INDEX IF NOT EXISTS idx_promotions_org_active '
          'ON promotions(organization_id, is_active)',
      'CREATE INDEX IF NOT EXISTS idx_promotion_tiers_promotion '
          'ON promotion_tiers(promotion_id)',
      'CREATE INDEX IF NOT EXISTS idx_price_list_items_list '
          'ON price_list_items(price_list_id)',
      'CREATE INDEX IF NOT EXISTS idx_price_list_items_variant '
          'ON price_list_items(variant_id)',
      'CREATE INDEX IF NOT EXISTS idx_stock_count_sheets_branch_status '
          'ON stock_count_sheets(branch_id, status)',
      'CREATE INDEX IF NOT EXISTS idx_stock_count_lines_sheet '
          'ON stock_count_lines(sheet_id)',
      'CREATE INDEX IF NOT EXISTS idx_stock_count_lines_variant '
          'ON stock_count_lines(variant_id)',
    ]) {
      await customStatement(statement);
    }
  }

  Future<void> _createPhaseDIndexes() async {
    for (final statement in [
      'CREATE INDEX IF NOT EXISTS idx_expenses_branch_incurred '
          'ON expenses(branch_id, incurred_at)',
      'CREATE INDEX IF NOT EXISTS idx_backup_metadata_updated '
          'ON backup_metadata(updated_at)',
    ]) {
      await customStatement(statement);
    }
  }

  Future<void> _createShiftIndexes() async {
    for (final statement in [
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_cash_shifts_open_per_cashier '
          'ON cash_shifts(branch_id, cashier_id) '
          "WHERE status = 'open' AND deleted_at IS NULL",
      'CREATE INDEX IF NOT EXISTS idx_cash_shifts_org_opened '
          'ON cash_shifts(organization_id, opened_at)',
      'CREATE INDEX IF NOT EXISTS idx_drawer_operations_shift '
          'ON drawer_operations(shift_id)',
      'CREATE INDEX IF NOT EXISTS idx_sales_shift ON sales(shift_id)',
      'CREATE INDEX IF NOT EXISTS idx_sale_returns_shift '
          'ON sale_returns(shift_id)',
      'CREATE INDEX IF NOT EXISTS idx_customer_transactions_shift '
          'ON customer_transactions(shift_id)',
      'CREATE INDEX IF NOT EXISTS idx_financial_transactions_shift '
          'ON financial_transactions(shift_id)',
    ]) {
      await customStatement(statement);
    }
  }

  Future<void> _createSyncOutbox() async {
    await customStatement('''
CREATE TABLE IF NOT EXISTS sync_outbox (
    id TEXT PRIMARY KEY,
    organization_id TEXT NOT NULL REFERENCES organizations(id),
    entity_type TEXT NOT NULL,
    entity_id TEXT NOT NULL,
    operation TEXT NOT NULL,
    payload_json TEXT NOT NULL,
    base_version INTEGER NOT NULL DEFAULT 0,
    local_version INTEGER NOT NULL DEFAULT 1,
    device_id TEXT NOT NULL,
    user_id TEXT REFERENCES users(id),
    status TEXT NOT NULL DEFAULT 'pending',
    attempt_count INTEGER NOT NULL DEFAULT 0,
    last_error TEXT,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    sent_at TEXT,
    server_version INTEGER
)''');
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_sync_outbox_pending '
      'ON sync_outbox(organization_id, status, created_at)',
    );
  }

  Future<void> _backfillRolePermissions(
    Map<String, Set<ZxPermission>> permissionsByRole,
  ) async {
    for (final entry in permissionsByRole.entries) {
      final existingRoles = await (select(roles)
            ..where(
              (role) =>
                  role.name.equals(entry.key) & role.isSystem.equals(true),
            ))
          .get();
      for (final role in existingRoles) {
        for (final permission in entry.value) {
          await into(rolePermissions).insertOnConflictUpdate(
            RolePermissionsCompanion.insert(
              roleId: role.id,
              permissionCode: permission.code,
            ),
          );
        }
      }
    }
  }

  Future<void> _seedPermissionCatalog() async {
    await batch((batch) {
      batch.insertAllOnConflictUpdate(
        permissions,
        [
          for (final permission in ZxPermission.values)
            PermissionsCompanion.insert(
              code: permission.code,
              description: permission.label,
            ),
        ],
      );
    });
  }

  Future<String?> getSetting(String key) async {
    final row = await (select(appSettings)..where((t) => t.key.equals(key)))
        .getSingleOrNull();
    return row?.value;
  }

  Future<void> setSetting(String key, String value) =>
      into(appSettings).insertOnConflictUpdate(
        AppSettingsCompanion.insert(key: key, value: value),
      );

  Future<void> deleteSetting(String key) =>
      (delete(appSettings)..where((t) => t.key.equals(key))).go();
}
