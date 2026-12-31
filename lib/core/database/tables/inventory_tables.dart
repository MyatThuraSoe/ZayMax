import 'package:drift/drift.dart';

import 'identity_tables.dart';
import 'product_tables.dart';

/// Current stock position for one variant in one branch.
///
/// This table is a cached balance. It is never written directly by a feature:
/// every change is produced by a [StockMovements] row inside the same database
/// transaction, so the balance can always be rebuilt from history.
@DataClassName('InventoryLevelRow')
class InventoryLevels extends Table {
  TextColumn get id => text()();
  TextColumn get organizationId => text().references(Organizations, #id)();
  TextColumn get branchId => text().references(Branches, #id)();
  TextColumn get productVariantId => text().references(ProductVariants, #id)();
  IntColumn get quantityOnHand => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();
  IntColumn get version => integer().withDefault(const Constant(1))();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
        {branchId, productVariantId},
      ];
}

/// Immutable stock history. Rows are append-only and are never edited or
/// deleted; a mistake is corrected with a compensating movement.
@DataClassName('StockMovementRow')
class StockMovements extends Table {
  TextColumn get id => text()();
  TextColumn get organizationId => text().references(Organizations, #id)();
  TextColumn get branchId => text().references(Branches, #id)();
  TextColumn get productVariantId => text().references(ProductVariants, #id)();

  /// Code of a [StockMovementType], for example `sale_issued`.
  TextColumn get movementType => text()();

  /// Signed change applied to the balance. Negative values remove stock.
  IntColumn get quantityDelta => integer()();

  /// Balance after this movement was applied, for fast auditing.
  IntColumn get quantityAfter => integer()();

  IntColumn get unitCostMinor => integer().nullable()();

  /// Origin document, for example `stock_adjustment`, `stock_transfer`,
  /// and later `sale` or `purchase`.
  TextColumn get referenceType => text().nullable()();
  TextColumn get referenceId => text().nullable()();

  TextColumn get reason => text().nullable()();
  TextColumn get reasonCode => text().withDefault(const Constant('other'))();
  TextColumn get note => text().nullable()();
  TextColumn get createdBy => text().nullable().references(Users, #id)();
  TextColumn get deviceId => text().nullable()();

  /// Guards against the same logical operation being applied twice. SQLite
  /// allows more than one null in a unique column, while real keys are unique.
  TextColumn get idempotencyKey => text().nullable().unique()();

  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Header of a stock take or manual correction.
@DataClassName('StockAdjustmentRow')
class StockAdjustments extends Table {
  TextColumn get id => text()();
  TextColumn get organizationId => text().references(Organizations, #id)();
  TextColumn get branchId => text().references(Branches, #id)();
  TextColumn get reason => text()();
  TextColumn get reasonCode => text().withDefault(const Constant('other'))();
  TextColumn get note => text().nullable()();
  TextColumn get createdBy => text().nullable().references(Users, #id)();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('StockCountSheetRow')
class StockCountSheets extends Table {
  TextColumn get id => text()();
  TextColumn get organizationId => text().references(Organizations, #id)();
  TextColumn get branchId => text().references(Branches, #id)();
  TextColumn get status => text().withDefault(const Constant('draft'))();
  TextColumn get scopeType => text().withDefault(const Constant('all'))();
  TextColumn get scopeValue => text().nullable()();
  TextColumn get scopeDescription => text()();
  TextColumn get createdBy => text().references(Users, #id)();
  TextColumn get submittedBy => text().nullable().references(Users, #id)();
  TextColumn get approvedBy => text().nullable().references(Users, #id)();
  TextColumn get rejectReason => text().nullable()();
  DateTimeColumn get submittedAt => dateTime().nullable()();
  DateTimeColumn get approvedAt => dateTime().nullable()();
  DateTimeColumn get rejectedAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  IntColumn get version => integer().withDefault(const Constant(1))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('StockCountLineRow')
class StockCountLines extends Table {
  TextColumn get id => text()();
  TextColumn get sheetId => text().references(StockCountSheets, #id)();
  TextColumn get variantId => text().references(ProductVariants, #id)();
  IntColumn get systemQtySnapshot => integer()();
  IntColumn get countedQty => integer().nullable()();
  IntColumn get unitCostMinorSnapshot => integer()();
  TextColumn get abcClass => text().withDefault(const Constant('C'))();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
        {sheetId, variantId},
      ];
}

@DataClassName('StockAdjustmentItemRow')
class StockAdjustmentItems extends Table {
  TextColumn get id => text()();
  TextColumn get adjustmentId => text().references(StockAdjustments, #id)();
  TextColumn get productVariantId => text().references(ProductVariants, #id)();
  IntColumn get previousQuantity => integer()();
  IntColumn get countedQuantity => integer()();
  IntColumn get quantityDelta => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Header of a branch to branch transfer.
@DataClassName('StockTransferRow')
class StockTransfers extends Table {
  TextColumn get id => text()();
  TextColumn get organizationId => text().references(Organizations, #id)();
  TextColumn get sourceBranchId => text().references(Branches, #id)();
  TextColumn get destinationBranchId => text().references(Branches, #id)();

  /// `completed` for the immediate transfers supported in this phase.
  /// In-transit handling arrives with delivery management.
  TextColumn get status => text().withDefault(const Constant('completed'))();
  TextColumn get note => text().nullable()();
  TextColumn get createdBy => text().nullable().references(Users, #id)();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get completedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('StockTransferItemRow')
class StockTransferItems extends Table {
  TextColumn get id => text()();
  TextColumn get transferId => text().references(StockTransfers, #id)();
  TextColumn get productVariantId => text().references(ProductVariants, #id)();
  IntColumn get quantity => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
