import 'package:drift/drift.dart';

import 'identity_tables.dart';
import 'product_tables.dart';
import 'shift_tables.dart';

@DataClassName('CustomerRow')
class Customers extends Table {
  TextColumn get id => text()();
  TextColumn get organizationId => text().references(Organizations, #id)();
  TextColumn get name => text()();
  TextColumn get phone => text().nullable()();
  TextColumn get email => text().nullable()();
  TextColumn get address => text().nullable()();
  IntColumn get creditLimitMinor => integer().withDefault(const Constant(0))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  IntColumn get version => integer().withDefault(const Constant(1))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('SaleRow')
class Sales extends Table {
  TextColumn get id => text()();
  TextColumn get organizationId => text().references(Organizations, #id)();
  TextColumn get branchId => text().references(Branches, #id)();
  TextColumn get receiptNumber => text()();
  TextColumn get customerId => text().nullable().references(Customers, #id)();
  TextColumn get status => text().withDefault(const Constant('completed'))();
  TextColumn get currencyCode => text().withDefault(const Constant('MMK'))();
  IntColumn get subtotalMinor => integer()();
  IntColumn get discountMinor => integer().withDefault(const Constant(0))();
  IntColumn get taxMinor => integer().withDefault(const Constant(0))();
  IntColumn get totalMinor => integer()();
  IntColumn get amountPaidMinor => integer()();
  IntColumn get changeMinor => integer().withDefault(const Constant(0))();
  TextColumn get note => text().nullable()();
  TextColumn get idempotencyKey => text().unique()();
  TextColumn get createdBy => text().references(Users, #id)();
  TextColumn get deviceId => text().nullable()();
  TextColumn get shiftId => text().nullable().references(CashShifts, #id)();
  TextColumn get priceListId => text().nullable()();
  TextColumn get voidReason => text().nullable()();
  TextColumn get voidedBy => text().nullable().references(Users, #id)();
  DateTimeColumn get voidedAt => dateTime().nullable()();
  DateTimeColumn get completedAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();
  IntColumn get version => integer().withDefault(const Constant(1))();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
        {organizationId, receiptNumber},
      ];
}

@DataClassName('SaleItemRow')
class SaleItems extends Table {
  TextColumn get id => text()();
  TextColumn get saleId => text().references(Sales, #id)();
  TextColumn get productVariantId => text().references(ProductVariants, #id)();
  TextColumn get productName => text()();
  TextColumn get variantName => text().nullable()();
  TextColumn get sku => text()();
  TextColumn get barcode => text().nullable()();
  IntColumn get quantity => integer()();
  IntColumn get unitPriceMinor => integer()();
  IntColumn get unitCostMinor => integer()();
  IntColumn get lineDiscountMinor => integer().withDefault(const Constant(0))();
  TextColumn get promotionId => text().nullable()();
  IntColumn get promotionSavingMinor =>
      integer().withDefault(const Constant(0))();
  IntColumn get lineTotalMinor => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('SalePaymentRow')
class SalePayments extends Table {
  TextColumn get id => text()();
  TextColumn get saleId => text().references(Sales, #id)();
  TextColumn get paymentMethod => text().withDefault(const Constant('cash'))();
  IntColumn get amountMinor => integer()();
  IntColumn get tenderedMinor => integer()();
  IntColumn get changeMinor => integer().withDefault(const Constant(0))();
  TextColumn get reference => text().nullable()();
  DateTimeColumn get paidAt => dateTime().clientDefault(DateTime.now)();
  TextColumn get createdBy => text().references(Users, #id)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('SaleDiscountRow')
class SaleDiscounts extends Table {
  TextColumn get id => text()();
  TextColumn get saleId => text().references(Sales, #id)();
  TextColumn get discountType => text()();
  IntColumn get value => integer()();
  IntColumn get amountMinor => integer()();
  TextColumn get reason => text().nullable()();
  TextColumn get authorizedBy => text().references(Users, #id)();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
