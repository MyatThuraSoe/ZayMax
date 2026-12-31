import 'package:drift/drift.dart';

import 'identity_tables.dart';
import 'shift_tables.dart';

@DataClassName('ExpenseCategoryRow')
class ExpenseCategories extends Table {
  TextColumn get id => text()();
  TextColumn get organizationId => text().references(Organizations, #id)();
  TextColumn get name => text()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  IntColumn get version => integer().withDefault(const Constant(1))();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
        {organizationId, name},
      ];
}

@DataClassName('ExpenseRow')
class Expenses extends Table {
  TextColumn get id => text()();
  TextColumn get organizationId => text().references(Organizations, #id)();
  TextColumn get branchId => text().references(Branches, #id)();
  TextColumn get categoryId => text().references(ExpenseCategories, #id)();
  TextColumn get description => text()();
  IntColumn get amountMinor => integer()();
  TextColumn get currencyCode => text().withDefault(const Constant('MMK'))();
  TextColumn get paymentMethod => text().withDefault(const Constant('cash'))();
  TextColumn get reference => text().nullable()();
  TextColumn get note => text().nullable()();
  TextColumn get attachmentPath => text().nullable()();
  TextColumn get idempotencyKey => text().unique()();
  TextColumn get createdBy => text().references(Users, #id)();
  DateTimeColumn get incurredAt => dateTime()();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  IntColumn get version => integer().withDefault(const Constant(1))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Append-only cash and financial event ledger.
///
/// Positive amounts are cash inflows and negative amounts are cash outflows.
/// Corrections are represented by new compensating entries, never by editing
/// historical rows. `idempotency_key` protects financial events from retries.
@DataClassName('FinancialTransactionRow')
class FinancialTransactions extends Table {
  TextColumn get id => text()();
  TextColumn get organizationId => text().references(Organizations, #id)();
  TextColumn get branchId => text().nullable().references(Branches, #id)();
  TextColumn get transactionType => text()();
  TextColumn get referenceType => text().nullable()();
  TextColumn get referenceId => text().nullable()();
  IntColumn get amountMinor => integer()();
  TextColumn get currencyCode => text().withDefault(const Constant('MMK'))();
  TextColumn get paymentMethod => text().withDefault(const Constant('cash'))();
  TextColumn get note => text().nullable()();
  TextColumn get idempotencyKey => text().unique()();
  TextColumn get createdBy => text().nullable().references(Users, #id)();
  TextColumn get shiftId => text().nullable().references(CashShifts, #id)();
  DateTimeColumn get occurredAt => dateTime()();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('AccountingAccountRow')
class AccountingAccounts extends Table {
  TextColumn get id => text()();
  TextColumn get organizationId => text().references(Organizations, #id)();
  TextColumn get code => text()();
  TextColumn get name => text()();
  TextColumn get accountType => text()();
  TextColumn get normalBalance => text()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
        {organizationId, code},
      ];
}

@DataClassName('AccountingJournalEntryRow')
class AccountingJournalEntries extends Table {
  TextColumn get id => text()();
  TextColumn get organizationId => text().references(Organizations, #id)();
  TextColumn get journalId => text()();
  TextColumn get accountId => text().references(AccountingAccounts, #id)();
  TextColumn get transactionType => text()();
  TextColumn get referenceType => text().nullable()();
  TextColumn get referenceId => text().nullable()();
  IntColumn get debitMinor => integer().withDefault(const Constant(0))();
  IntColumn get creditMinor => integer().withDefault(const Constant(0))();
  TextColumn get idempotencyKey => text().unique()();
  TextColumn get createdBy => text().nullable().references(Users, #id)();
  DateTimeColumn get occurredAt => dateTime()();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('MonthlyAccountingClosureRow')
class MonthlyAccountingClosures extends Table {
  TextColumn get id => text()();
  TextColumn get organizationId => text().references(Organizations, #id)();
  DateTimeColumn get periodStart => dateTime()();
  DateTimeColumn get periodEnd => dateTime()();
  IntColumn get debitMinor => integer()();
  IntColumn get creditMinor => integer()();
  TextColumn get status => text().withDefault(const Constant('closed'))();
  TextColumn get closedBy => text().references(Users, #id)();
  DateTimeColumn get closedAt => dateTime().clientDefault(DateTime.now)();
  TextColumn get reopenedBy => text().nullable().references(Users, #id)();
  DateTimeColumn get reopenedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
        {organizationId, periodStart, periodEnd},
      ];
}
