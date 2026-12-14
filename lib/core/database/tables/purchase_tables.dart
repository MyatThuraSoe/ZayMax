import 'package:drift/drift.dart';

import 'identity_tables.dart';
import 'product_tables.dart';

@DataClassName('SupplierRow')
class Suppliers extends Table {
  TextColumn get id => text()();
  TextColumn get organizationId => text().references(Organizations, #id)();
  TextColumn get name => text()();
  TextColumn get contactName => text().nullable()();
  TextColumn get phone => text().nullable()();
  TextColumn get email => text().nullable()();
  TextColumn get address => text().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  IntColumn get version => integer().withDefault(const Constant(1))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('PurchaseRow')
class Purchases extends Table {
  TextColumn get id => text()();
  TextColumn get organizationId => text().references(Organizations, #id)();
  TextColumn get branchId => text().references(Branches, #id)();
  TextColumn get supplierId => text().references(Suppliers, #id)();
  TextColumn get purchaseNumber => text()();
  TextColumn get supplierInvoiceNumber => text().nullable()();
  TextColumn get status => text().withDefault(const Constant('draft'))();
  TextColumn get currencyCode => text().withDefault(const Constant('MMK'))();
  IntColumn get subtotalMinor => integer().withDefault(const Constant(0))();
  IntColumn get totalMinor => integer().withDefault(const Constant(0))();
  IntColumn get amountPaidMinor => integer().withDefault(const Constant(0))();
  TextColumn get note => text().nullable()();
  TextColumn get idempotencyKey => text().unique()();
  TextColumn get createdBy => text().references(Users, #id)();
  TextColumn get receivedBy => text().nullable().references(Users, #id)();
  TextColumn get deviceId => text().nullable()();
  DateTimeColumn get orderedAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get receivedAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();
  IntColumn get version => integer().withDefault(const Constant(1))();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
        {organizationId, purchaseNumber},
      ];
}

@DataClassName('PurchaseItemRow')
class PurchaseItems extends Table {
  TextColumn get id => text()();
  TextColumn get purchaseId => text().references(Purchases, #id)();
  TextColumn get productVariantId => text().references(ProductVariants, #id)();
  TextColumn get productName => text()();
  TextColumn get variantName => text().nullable()();
  TextColumn get sku => text()();
  IntColumn get quantityOrdered => integer()();
  IntColumn get quantityReceived => integer().withDefault(const Constant(0))();
  IntColumn get unitCostMinor => integer()();
  IntColumn get lineTotalMinor => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('PurchasePaymentRow')
class PurchasePayments extends Table {
  TextColumn get id => text()();
  TextColumn get purchaseId => text().references(Purchases, #id)();
  TextColumn get paymentMethod => text().withDefault(const Constant('cash'))();
  IntColumn get amountMinor => integer()();
  TextColumn get reference => text().nullable()();
  TextColumn get idempotencyKey => text().nullable().unique()();
  TextColumn get createdBy => text().references(Users, #id)();
  DateTimeColumn get paidAt => dateTime().clientDefault(DateTime.now)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('PurchaseReceiptEventRow')
class PurchaseReceiptEvents extends Table {
  TextColumn get id => text()();
  TextColumn get organizationId => text().references(Organizations, #id)();
  TextColumn get branchId => text().references(Branches, #id)();
  TextColumn get purchaseId => text().references(Purchases, #id)();
  TextColumn get purchaseItemId =>
      text().references(PurchaseItems, #id)();
  IntColumn get quantity => integer()();
  IntColumn get amountMinor => integer()();
  TextColumn get idempotencyKey => text().unique()();
  DateTimeColumn get occurredAt => dateTime()();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('SupplierReturnRow')
class SupplierReturns extends Table {
  TextColumn get id => text()();
  TextColumn get organizationId => text().references(Organizations, #id)();
  TextColumn get branchId => text().references(Branches, #id)();
  TextColumn get supplierId => text().references(Suppliers, #id)();
  TextColumn get purchaseId => text().nullable().references(Purchases, #id)();
  TextColumn get returnNumber => text()();
  TextColumn get status => text().withDefault(const Constant('completed'))();
  IntColumn get totalMinor => integer()();
  IntColumn get reimbursementMinor =>
      integer().withDefault(const Constant(0))();
  TextColumn get settlementType =>
      text().withDefault(const Constant('none'))();
  TextColumn get reason => text()();
  TextColumn get note => text().nullable()();
  TextColumn get idempotencyKey => text().unique()();
  TextColumn get createdBy => text().references(Users, #id)();
  TextColumn get deviceId => text().nullable()();
  DateTimeColumn get completedAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('SupplierReturnItemRow')
class SupplierReturnItems extends Table {
  TextColumn get id => text()();
  TextColumn get supplierReturnId => text().references(SupplierReturns, #id)();
  TextColumn get productVariantId => text().references(ProductVariants, #id)();
  IntColumn get quantity => integer()();
  IntColumn get unitCostMinor => integer()();
  IntColumn get lineTotalMinor => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
