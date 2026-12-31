import 'package:drift/drift.dart';

import 'identity_tables.dart';

@DataClassName('CashShiftRow')
class CashShifts extends Table {
  TextColumn get id => text()();
  TextColumn get organizationId => text().references(Organizations, #id)();
  TextColumn get branchId => text().references(Branches, #id)();
  TextColumn get cashierId => text().references(Users, #id)();
  TextColumn get status => text().withDefault(const Constant('open'))();
  IntColumn get openingFloatMinor => integer().withDefault(const Constant(0))();
  IntColumn get countedCashMinor => integer().nullable()();
  IntColumn get expectedCashMinor => integer().nullable()();
  IntColumn get varianceMinor => integer().nullable()();
  IntColumn get toleranceMinorSnapshot =>
      integer().withDefault(const Constant(0))();
  BoolColumn get blindClose => boolean().withDefault(const Constant(false))();
  DateTimeColumn get openedAt => dateTime()();
  DateTimeColumn get closedAt => dateTime().nullable()();
  TextColumn get openedBy => text().references(Users, #id)();
  TextColumn get closedBy => text().nullable().references(Users, #id)();
  TextColumn get approvedBy => text().nullable().references(Users, #id)();
  TextColumn get notes => text().nullable()();
  TextColumn get closeNotes => text().nullable()();
  TextColumn get forceCloseReason => text().nullable()();
  IntColumn get version => integer().withDefault(const Constant(1))();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('DrawerOperationRow')
class DrawerOperations extends Table {
  TextColumn get id => text()();
  TextColumn get organizationId => text().references(Organizations, #id)();
  TextColumn get branchId => text().references(Branches, #id)();
  TextColumn get shiftId => text().references(CashShifts, #id)();
  TextColumn get operationType => text()();
  IntColumn get amountMinor => integer()();
  TextColumn get note => text().nullable()();
  TextColumn get createdBy => text().references(Users, #id)();
  IntColumn get version => integer().withDefault(const Constant(1))();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
