import 'package:drift/drift.dart';

import 'identity_tables.dart';
import 'product_tables.dart';
import 'sales_tables.dart';
import 'shift_tables.dart';

/// Append-only customer account/history entries. Positive amounts increase
/// the customer's balance; negative amounts reduce it.
@DataClassName('CustomerTransactionRow')
class CustomerTransactions extends Table {
  TextColumn get id => text()();
  TextColumn get organizationId => text().references(Organizations, #id)();
  TextColumn get customerId => text().references(Customers, #id)();
  TextColumn get transactionType => text()();
  TextColumn get referenceType => text().nullable()();
  TextColumn get referenceId => text().nullable()();
  IntColumn get amountMinor => integer()();
  IntColumn get balanceAfterMinor => integer()();
  TextColumn get note => text().nullable()();
  TextColumn get createdBy => text().nullable().references(Users, #id)();
  TextColumn get shiftId => text().nullable().references(CashShifts, #id)();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('OrderRow')
class Orders extends Table {
  TextColumn get id => text()();
  TextColumn get organizationId => text().references(Organizations, #id)();
  TextColumn get branchId => text().references(Branches, #id)();
  TextColumn get orderNumber => text()();
  TextColumn get customerId => text().nullable().references(Customers, #id)();
  TextColumn get source => text().withDefault(const Constant('other'))();
  TextColumn get status => text().withDefault(const Constant('draft'))();
  TextColumn get paymentStatus =>
      text().withDefault(const Constant('unpaid'))();
  TextColumn get currencyCode => text().withDefault(const Constant('MMK'))();
  IntColumn get subtotalMinor => integer()();
  IntColumn get discountMinor => integer().withDefault(const Constant(0))();
  IntColumn get deliveryFeeMinor => integer().withDefault(const Constant(0))();
  IntColumn get totalMinor => integer()();
  IntColumn get amountPaidMinor => integer().withDefault(const Constant(0))();
  TextColumn get recipientName => text().nullable()();
  TextColumn get recipientPhone => text().nullable()();
  TextColumn get deliveryAddress => text().nullable()();
  TextColumn get note => text().nullable()();
  TextColumn get idempotencyKey => text().unique()();
  TextColumn get createdBy => text().references(Users, #id)();
  DateTimeColumn get orderedAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get completedAt => dateTime().nullable()();
  DateTimeColumn get cancelledAt => dateTime().nullable()();
  IntColumn get version => integer().withDefault(const Constant(1))();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
        {organizationId, orderNumber},
      ];
}

@DataClassName('OrderItemRow')
class OrderItems extends Table {
  TextColumn get id => text()();
  TextColumn get orderId => text().references(Orders, #id)();
  TextColumn get productVariantId => text().references(ProductVariants, #id)();
  TextColumn get productName => text()();
  TextColumn get variantName => text().nullable()();
  TextColumn get sku => text()();
  IntColumn get quantity => integer()();
  IntColumn get unitPriceMinor => integer()();
  IntColumn get lineTotalMinor => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('DeliveryRow')
class Deliveries extends Table {
  TextColumn get id => text()();
  TextColumn get organizationId => text().references(Organizations, #id)();
  TextColumn get branchId => text().references(Branches, #id)();
  TextColumn get orderId => text().references(Orders, #id)();
  TextColumn get deliveryNumber => text()();
  TextColumn get status => text().withDefault(const Constant('pending'))();
  TextColumn get recipientName => text()();
  TextColumn get recipientPhone => text()();
  TextColumn get deliveryAddress => text()();
  TextColumn get courierName => text().nullable()();
  TextColumn get trackingReference => text().nullable()();
  IntColumn get feeMinor => integer().withDefault(const Constant(0))();
  TextColumn get note => text().nullable()();
  TextColumn get createdBy => text().references(Users, #id)();
  DateTimeColumn get scheduledAt => dateTime().nullable()();
  DateTimeColumn get deliveredAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();
  IntColumn get version => integer().withDefault(const Constant(1))();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
        {organizationId, deliveryNumber},
        {orderId},
      ];
}

@DataClassName('DeliveryItemRow')
class DeliveryItems extends Table {
  TextColumn get id => text()();
  TextColumn get deliveryId => text().references(Deliveries, #id)();
  TextColumn get orderItemId => text().references(OrderItems, #id)();
  TextColumn get productName => text()();
  TextColumn get variantName => text().nullable()();
  TextColumn get sku => text()();
  IntColumn get quantity => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
