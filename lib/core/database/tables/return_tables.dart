import 'package:drift/drift.dart';

import 'identity_tables.dart';
import 'sales_tables.dart';
import 'shift_tables.dart';

@DataClassName('SaleReturnRow')
class SaleReturns extends Table {
  TextColumn get id => text()();
  TextColumn get organizationId => text().references(Organizations, #id)();
  TextColumn get branchId => text().references(Branches, #id)();
  TextColumn get saleId => text().references(Sales, #id)();
  TextColumn get returnNumber => text()();
  TextColumn get status => text().withDefault(const Constant('completed'))();
  IntColumn get refundMinor => integer()();
  IntColumn get taxRefundMinor => integer().withDefault(const Constant(0))();
  TextColumn get reason => text()();
  TextColumn get note => text().nullable()();
  TextColumn get idempotencyKey => text().unique()();
  TextColumn get createdBy => text().references(Users, #id)();
  TextColumn get deviceId => text().nullable()();
  TextColumn get shiftId => text().nullable().references(CashShifts, #id)();
  DateTimeColumn get completedAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
        {organizationId, returnNumber},
      ];
}

@DataClassName('SaleReturnItemRow')
class SaleReturnItems extends Table {
  TextColumn get id => text()();
  TextColumn get saleReturnId => text().references(SaleReturns, #id)();
  TextColumn get saleItemId => text().references(SaleItems, #id)();
  IntColumn get quantity => integer()();
  IntColumn get refundMinor => integer()();
  BoolColumn get restockable => boolean()();
  TextColumn get condition => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('RefundRow')
class Refunds extends Table {
  TextColumn get id => text()();
  TextColumn get saleReturnId => text().references(SaleReturns, #id)();
  TextColumn get paymentMethod => text().withDefault(const Constant('cash'))();
  IntColumn get amountMinor => integer()();
  TextColumn get reference => text().nullable()();
  TextColumn get createdBy => text().references(Users, #id)();
  DateTimeColumn get refundedAt => dateTime().clientDefault(DateTime.now)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
