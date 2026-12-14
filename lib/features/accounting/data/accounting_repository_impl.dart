import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/utils/result.dart';
import '../domain/entities/accounting_entities.dart';
import '../domain/repositories/accounting_repository.dart';

class AccountingRepositoryImpl implements AccountingRepository {
  AccountingRepositoryImpl(this._database);

  final AppDatabase _database;
  final Uuid _uuid = const Uuid();

  static const _defaultAccounts = [
    ('1000', 'Cash', 'asset', 'debit'),
    ('4000', 'Sales revenue', 'revenue', 'credit'),
    ('4100', 'Sales returns', 'revenue', 'debit'),
    ('5000', 'Purchases', 'expense', 'debit'),
    ('5100', 'Expenses', 'expense', 'debit'),
    ('2000', 'Supplier payables', 'liability', 'credit'),
    ('1200', 'Supplier credit receivable', 'asset', 'debit'),
  ];

  @override
  Stream<List<AccountingAccount>> watchAccounts(String organizationId) =>
      (_database.select(_database.accountingAccounts)
            ..where(
              (row) =>
                  row.organizationId.equals(organizationId) &
                  row.isActive.equals(true),
            )
            ..orderBy([(row) => OrderingTerm.asc(row.code)]))
          .watch()
          .map(
            (rows) => [
              for (final row in rows)
                AccountingAccount(
                  id: row.id,
                  code: row.code,
                  name: row.name,
                  accountType: row.accountType,
                  normalBalance: row.normalBalance,
                ),
            ],
          );

  @override
  Stream<List<AccountingJournalLine>> watchJournalLines({
    required String organizationId,
    required DateTime from,
    required DateTime to,
  }) {
    final query = _database.select(_database.accountingJournalEntries).join([
      innerJoin(
        _database.accountingAccounts,
        _database.accountingAccounts.id
            .equalsExp(_database.accountingJournalEntries.accountId),
      ),
    ])
      ..where(
        _database.accountingJournalEntries.organizationId
                .equals(organizationId) &
            _database.accountingJournalEntries.occurredAt
                .isBiggerOrEqualValue(from) &
            _database.accountingJournalEntries.occurredAt
                .isSmallerThanValue(to),
      )
      ..orderBy([
        OrderingTerm.desc(
          _database.accountingJournalEntries.occurredAt,
        ),
      ]);
    return query.watch().map(
          (rows) => [
            for (final row in rows)
              AccountingJournalLine(
                id: row.readTable(_database.accountingJournalEntries).id,
                journalId:
                    row.readTable(_database.accountingJournalEntries).journalId,
                accountCode:
                    row.readTable(_database.accountingAccounts).code,
                accountName:
                    row.readTable(_database.accountingAccounts).name,
                transactionType: row
                    .readTable(_database.accountingJournalEntries)
                    .transactionType,
                debitMinor:
                    row.readTable(_database.accountingJournalEntries).debitMinor,
                creditMinor:
                    row.readTable(_database.accountingJournalEntries).creditMinor,
                occurredAt:
                    row.readTable(_database.accountingJournalEntries).occurredAt,
              ),
          ],
        );
  }

  @override
  Future<AccountingMonthlySummary> monthlySummary({
    required String organizationId,
    required DateTime from,
    required DateTime to,
  }) async {
    await _ensureDefaultAccounts(organizationId);
    final query = _database.select(_database.accountingJournalEntries).join([
      innerJoin(
        _database.accountingAccounts,
        _database.accountingAccounts.id
            .equalsExp(_database.accountingJournalEntries.accountId),
      ),
    ])
      ..where(
        _database.accountingJournalEntries.organizationId
                .equals(organizationId) &
            _database.accountingJournalEntries.occurredAt
                .isBiggerOrEqualValue(from) &
            _database.accountingJournalEntries.occurredAt
                .isSmallerThanValue(to),
      );
    final rows = await query.get();
    final totals = <String, _AccountTotals>{};
    for (final row in rows) {
      final account = row.readTable(_database.accountingAccounts);
      final entry = row.readTable(_database.accountingJournalEntries);
      final current = totals.putIfAbsent(
        account.code,
        () => _AccountTotals(
          code: account.code,
          name: account.name,
          accountType: account.accountType,
        ),
      );
      current.debit += entry.debitMinor;
      current.credit += entry.creditMinor;
    }
    return AccountingMonthlySummary(
      periodStart: from,
      periodEnd: to,
      accounts: [
        for (final account in totals.values)
          AccountingMonthlyAccount(
            code: account.code,
            name: account.name,
            accountType: account.accountType,
            debitMinor: account.debit,
            creditMinor: account.credit,
          ),
      ],
    );
  }

  @override
  Future<Result<void>> closeMonth({
    required String organizationId,
    required String userId,
    required DateTime from,
    required DateTime to,
  }) async {
    try {
      await _database.transaction(() async {
        await _ensureDefaultAccounts(organizationId);
        final existing = await (_database.select(
                  _database.monthlyAccountingClosures,
                )
                  ..where(
                    (row) =>
                        row.organizationId.equals(organizationId) &
                        row.periodStart.equals(from) &
                        row.periodEnd.equals(to),
                  ))
              .getSingleOrNull();
        if (existing != null) return;
        final transactions = await (_database.select(
                  _database.financialTransactions,
                )
                  ..where(
                    (row) =>
                        row.organizationId.equals(organizationId) &
                        row.occurredAt.isBiggerOrEqualValue(from) &
                        row.occurredAt.isSmallerThanValue(to),
                  ))
              .get();
        for (final transaction in transactions) {
          await _createJournalLines(
            organizationId: organizationId,
            userId: userId,
            transaction: transaction,
          );
        }
        final summary = await monthlySummary(
          organizationId: organizationId,
          from: from,
          to: to,
        );
        await _database.into(_database.monthlyAccountingClosures).insert(
              MonthlyAccountingClosuresCompanion.insert(
                id: _uuid.v4(),
                organizationId: organizationId,
                periodStart: from,
                periodEnd: to,
                debitMinor: summary.debitMinor,
                creditMinor: summary.creditMinor,
                closedBy: userId,
              ),
            );
      });
      return const Success(null);
    } catch (error, stack) {
      AppLogger.error(
        'Monthly accounting close failed',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(
        DatabaseFailure('Could not close the accounting month.'),
      );
    }
  }

  Future<void> _ensureDefaultAccounts(String organizationId) async {
    for (final (code, name, type, normal) in _defaultAccounts) {
      await _database.into(_database.accountingAccounts).insertOnConflictUpdate(
            AccountingAccountsCompanion.insert(
              id: 'account:$organizationId:$code',
              organizationId: organizationId,
              code: code,
              name: name,
              accountType: type,
              normalBalance: normal,
            ),
          );
    }
  }

  Future<void> _createJournalLines({
    required String organizationId,
    required String userId,
    required FinancialTransactionRow transaction,
  }) async {
    final existing = await (_database.select(
              _database.accountingJournalEntries,
            )
              ..where(
                (row) =>
                    row.organizationId.equals(organizationId) &
                    row.journalId.equals(transaction.id),
              ))
          .get();
    if (existing.isNotEmpty) return;
    final amount = transaction.amountMinor.abs();
    final mapping = _mapping(transaction.transactionType);
    if (mapping == null) return;
    final debitAccount = await _accountByCode(
      organizationId,
      mapping.$1,
    );
    final creditAccount = await _accountByCode(
      organizationId,
      mapping.$2,
    );
    await _insertLine(
      organizationId: organizationId,
      userId: userId,
      transaction: transaction,
      account: debitAccount,
      debitMinor: amount,
      creditMinor: 0,
    );
    await _insertLine(
      organizationId: organizationId,
      userId: userId,
      transaction: transaction,
      account: creditAccount,
      debitMinor: 0,
      creditMinor: amount,
    );
  }

  Future<AccountingAccountRow> _accountByCode(
    String organizationId,
    String code,
  ) =>
      (_database.select(_database.accountingAccounts)
            ..where(
              (row) =>
                  row.organizationId.equals(organizationId) &
                  row.code.equals(code),
            ))
          .getSingle();

  Future<void> _insertLine({
    required String organizationId,
    required String userId,
    required FinancialTransactionRow transaction,
    required AccountingAccountRow account,
    required int debitMinor,
    required int creditMinor,
  }) =>
      _database.into(_database.accountingJournalEntries).insert(
            AccountingJournalEntriesCompanion.insert(
              id: _uuid.v4(),
              organizationId: organizationId,
              journalId: transaction.id,
              accountId: account.id,
              transactionType: transaction.transactionType,
              referenceType: transaction.referenceType == null
                  ? const Value.absent()
                  : Value(transaction.referenceType),
              referenceId: transaction.referenceId == null
                  ? const Value.absent()
                  : Value(transaction.referenceId),
              debitMinor: Value(debitMinor),
              creditMinor: Value(creditMinor),
              idempotencyKey:
                  '${transaction.id}:${account.code}:${debitMinor > 0 ? 'debit' : 'credit'}',
              createdBy: Value(userId),
              occurredAt: transaction.occurredAt,
            ),
          );

  (String, String)? _mapping(String transactionType) => switch (
        transactionType,
      ) {
        'sale_payment' || 'order_payment' => ('1000', '4000'),
        'customer_refund' => ('4100', '1000'),
        'purchase_payment' => ('5000', '1000'),
        'expense' => ('5100', '1000'),
        'expense_reversal' => ('1000', '5100'),
        'supplier_return_reimbursement' => ('1000', '2000'),
        'supplier_return_credit' => ('1200', '2000'),
        _ => null,
      };
}

class _AccountTotals {
  _AccountTotals({
    required this.code,
    required this.name,
    required this.accountType,
  });

  final String code;
  final String name;
  final String accountType;
  int debit = 0;
  int credit = 0;
}
