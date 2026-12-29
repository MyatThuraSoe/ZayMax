import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/audit/audit_event_writer.dart';
import '../../../core/database/app_database.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/permissions/permission_check.dart';
import '../../../core/permissions/permissions.dart';
import '../../../core/utils/result.dart';
import '../domain/entities/accounting_entities.dart';
import '../domain/repositories/accounting_repository.dart';

class AccountingRepositoryImpl implements AccountingRepository {
  AccountingRepositoryImpl(this._database);

  final AppDatabase _database;
  final Uuid _uuid = const Uuid();
  PermissionCheck get _permissions => PermissionCheck(_database);

  static const _defaultAccounts = [
    ('1000', 'Cash', 'asset', 'debit'),
    ('1300', 'Inventory', 'asset', 'debit'),
    ('4000', 'Sales revenue', 'revenue', 'credit'),
    ('4100', 'Sales returns', 'revenue', 'debit'),
    ('5000', 'Purchases', 'expense', 'debit'),
    ('5100', 'Expenses', 'expense', 'debit'),
    ('5200', 'Cost of goods sold', 'expense', 'debit'),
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
                accountCode: row.readTable(_database.accountingAccounts).code,
                accountName: row.readTable(_database.accountingAccounts).name,
                transactionType: row
                    .readTable(_database.accountingJournalEntries)
                    .transactionType,
                debitMinor: row
                    .readTable(_database.accountingJournalEntries)
                    .debitMinor,
                creditMinor: row
                    .readTable(_database.accountingJournalEntries)
                    .creditMinor,
                occurredAt: row
                    .readTable(_database.accountingJournalEntries)
                    .occurredAt,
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
  Future<bool> isMonthClosed({
    required String organizationId,
    required DateTime from,
    required DateTime to,
  }) async {
    final closure = await (_database.select(_database.monthlyAccountingClosures)
          ..where(
            (row) =>
                row.organizationId.equals(organizationId) &
                row.periodStart.equals(from) &
                row.periodEnd.equals(to) &
                row.status.equals('closed'),
          ))
        .getSingleOrNull();
    return closure != null;
  }

  @override
  Future<Result<void>> closeMonth({
    required String organizationId,
    required String userId,
    required DateTime from,
    required DateTime to,
  }) async {
    final monthStart = DateTime(from.year, from.month, 1);
    final nextMonth = DateTime(from.year, from.month + 1, 1);
    final currentMonthStart =
        DateTime(DateTime.now().year, DateTime.now().month, 1);
    if (from != monthStart || to != nextMonth) {
      return const FailureResult(
        ValidationFailure('Select one complete calendar month to close.'),
      );
    }
    if (to.isAfter(currentMonthStart)) {
      return const FailureResult(
        ValidationFailure('The current or a future month cannot be closed.'),
      );
    }
    try {
      final allowed = await _permissions.has(
        userId: userId,
        organizationId: organizationId,
        permissionCode: ZxPermission.manageAccounting.code,
      );
      if (!allowed) {
        return const FailureResult(
          PermissionFailure(
            'You do not have permission to close accounting periods.',
          ),
        );
      }
      await _database.transaction(() async {
        await _ensureDefaultAccounts(organizationId);
        final existing = await (_database.select(
          _database.monthlyAccountingClosures,
        )..where(
                (row) =>
                    row.organizationId.equals(organizationId) &
                    row.periodStart.equals(from) &
                    row.periodEnd.equals(to),
              ))
            .getSingleOrNull();
        if (existing?.status == 'closed') return;
        final transactions = await (_database.select(
          _database.financialTransactions,
        )..where(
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
        final receiptEvents = await (_database.select(
          _database.purchaseReceiptEvents,
        )..where(
                (row) =>
                    row.organizationId.equals(organizationId) &
                    row.occurredAt.isBiggerOrEqualValue(from) &
                    row.occurredAt.isSmallerThanValue(to),
              ))
            .get();
        for (final event in receiptEvents) {
          await _createPurchaseReceiptLines(
            organizationId: organizationId,
            userId: userId,
            event: event,
          );
        }
        final saleItems = await (_database.select(_database.saleItems).join([
          innerJoin(
            _database.sales,
            _database.sales.id.equalsExp(_database.saleItems.saleId),
          ),
        ])
              ..where(
                _database.sales.organizationId.equals(organizationId) &
                    _database.sales.status
                        .isIn(['completed', 'partially_returned', 'returned']) &
                    _database.sales.completedAt.isBiggerOrEqualValue(from) &
                    _database.sales.completedAt.isSmallerThanValue(to),
              ))
            .get();
        for (final row in saleItems) {
          await _createSaleCogsLines(
            organizationId: organizationId,
            userId: userId,
            sale: row.readTable(_database.sales),
            item: row.readTable(_database.saleItems),
          );
        }
        final returnItems = await (_database
                .select(
          _database.saleReturnItems,
        )
                .join([
          innerJoin(
            _database.saleReturns,
            _database.saleReturns.id
                .equalsExp(_database.saleReturnItems.saleReturnId),
          ),
          innerJoin(
            _database.saleItems,
            _database.saleItems.id
                .equalsExp(_database.saleReturnItems.saleItemId),
          ),
        ])
              ..where(
                _database.saleReturns.organizationId.equals(organizationId) &
                    _database.saleReturnItems.restockable.equals(true) &
                    _database.saleReturns.completedAt
                        .isBiggerOrEqualValue(from) &
                    _database.saleReturns.completedAt.isSmallerThanValue(to),
              ))
            .get();
        for (final row in returnItems) {
          await _createReturnCogsLines(
            organizationId: organizationId,
            userId: userId,
            saleReturn: row.readTable(_database.saleReturns),
            returnItem: row.readTable(_database.saleReturnItems),
            saleItem: row.readTable(_database.saleItems),
          );
        }
        final summary = await monthlySummary(
          organizationId: organizationId,
          from: from,
          to: to,
        );
        final closureId = existing?.id ?? _uuid.v4();
        final closedAt = DateTime.now();
        if (existing == null) {
          await _database.into(_database.monthlyAccountingClosures).insert(
                MonthlyAccountingClosuresCompanion.insert(
                  id: closureId,
                  organizationId: organizationId,
                  periodStart: from,
                  periodEnd: to,
                  debitMinor: summary.debitMinor,
                  creditMinor: summary.creditMinor,
                  closedBy: userId,
                ),
              );
        } else {
          await (_database.update(_database.monthlyAccountingClosures)
                ..where((row) => row.id.equals(existing.id)))
              .write(
            MonthlyAccountingClosuresCompanion(
              status: const Value('closed'),
              closedBy: Value(userId),
              closedAt: Value(closedAt),
              debitMinor: Value(summary.debitMinor),
              creditMinor: Value(summary.creditMinor),
            ),
          );
        }
        await AuditEventWriter(_database).record(
          organizationId: organizationId,
          branchId: null,
          actorUserId: userId,
          action: 'accounting_period.closed',
          entityType: 'accounting_period',
          entityId: closureId,
          referenceType: 'accounting_period',
          referenceId: closureId,
          occurredAt: closedAt,
          details: {
            'period_start_ms': from.millisecondsSinceEpoch,
            'period_end_ms': to.millisecondsSinceEpoch,
            'debit_minor': summary.debitMinor,
            'credit_minor': summary.creditMinor,
          },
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

  @override
  Future<Result<void>> reopenMonth({
    required String organizationId,
    required String userId,
    required DateTime from,
    required DateTime to,
  }) async {
    try {
      final allowed = await _permissions.has(
        userId: userId,
        organizationId: organizationId,
        permissionCode: ZxPermission.manageAccounting.code,
      );
      if (!allowed) {
        return const FailureResult(
          PermissionFailure(
            'You do not have permission to reopen accounting periods.',
          ),
        );
      }
      final reopened = await _database.transaction(() async {
        final closure = await (_database.select(
          _database.monthlyAccountingClosures,
        )..where(
                (row) =>
                    row.organizationId.equals(organizationId) &
                    row.periodStart.equals(from) &
                    row.periodEnd.equals(to) &
                    row.status.equals('closed'),
              ))
            .getSingleOrNull();
        if (closure == null) return false;
        final reopenedAt = DateTime.now();
        await (_database.update(_database.monthlyAccountingClosures)
              ..where((row) => row.id.equals(closure.id)))
            .write(
          MonthlyAccountingClosuresCompanion(
            status: const Value('reopened'),
            reopenedBy: Value(userId),
            reopenedAt: Value(reopenedAt),
          ),
        );
        await AuditEventWriter(_database).record(
          organizationId: organizationId,
          branchId: null,
          actorUserId: userId,
          action: 'accounting_period.reopened',
          entityType: 'accounting_period',
          entityId: closure.id,
          referenceType: 'accounting_period',
          referenceId: closure.id,
          occurredAt: reopenedAt,
          details: {
            'period_start_ms': from.millisecondsSinceEpoch,
            'period_end_ms': to.millisecondsSinceEpoch,
          },
        );
        return true;
      });
      if (!reopened) {
        return const FailureResult(
          ValidationFailure('This accounting month is not closed.'),
        );
      }
      return const Success(null);
    } catch (error, stack) {
      AppLogger.error(
        'Monthly accounting reopen failed',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(
        DatabaseFailure('Could not reopen the accounting month.'),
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

  Future<void> _createPurchaseReceiptLines({
    required String organizationId,
    required String userId,
    required PurchaseReceiptEventRow event,
  }) async {
    final inventory = await _accountByCode(organizationId, '1300');
    final payable = await _accountByCode(organizationId, '2000');
    final journalId = 'purchase_receipt:${event.id}';
    await _insertJournalLine(
      organizationId: organizationId,
      userId: userId,
      journalId: journalId,
      transactionType: 'purchase_receipt',
      referenceType: 'purchase',
      referenceId: event.purchaseId,
      occurredAt: event.occurredAt,
      account: inventory,
      debitMinor: event.amountMinor,
      creditMinor: 0,
      suffix: event.id,
    );
    await _insertJournalLine(
      organizationId: organizationId,
      userId: userId,
      journalId: journalId,
      transactionType: 'purchase_receipt',
      referenceType: 'purchase',
      referenceId: event.purchaseId,
      occurredAt: event.occurredAt,
      account: payable,
      debitMinor: 0,
      creditMinor: event.amountMinor,
      suffix: event.id,
    );
  }

  Future<void> _createSaleCogsLines({
    required String organizationId,
    required String userId,
    required SaleRow sale,
    required SaleItemRow item,
  }) async {
    final cogs = await _accountByCode(organizationId, '5200');
    final inventory = await _accountByCode(organizationId, '1300');
    final amount = item.unitCostMinor * item.quantity;
    final journalId = 'sale_cogs:${sale.id}';
    await _insertJournalLine(
      organizationId: organizationId,
      userId: userId,
      journalId: journalId,
      transactionType: 'sale_cogs',
      referenceType: 'sale',
      referenceId: sale.id,
      occurredAt: sale.completedAt,
      account: cogs,
      debitMinor: amount,
      creditMinor: 0,
      suffix: item.id,
    );
    await _insertJournalLine(
      organizationId: organizationId,
      userId: userId,
      journalId: journalId,
      transactionType: 'sale_cogs',
      referenceType: 'sale',
      referenceId: sale.id,
      occurredAt: sale.completedAt,
      account: inventory,
      debitMinor: 0,
      creditMinor: amount,
      suffix: item.id,
    );
  }

  Future<void> _createReturnCogsLines({
    required String organizationId,
    required String userId,
    required SaleReturnRow saleReturn,
    required SaleReturnItemRow returnItem,
    required SaleItemRow saleItem,
  }) async {
    final cogs = await _accountByCode(organizationId, '5200');
    final inventory = await _accountByCode(organizationId, '1300');
    final amount = saleItem.unitCostMinor * returnItem.quantity;
    final journalId = 'sale_return_cogs:${saleReturn.id}';
    await _insertJournalLine(
      organizationId: organizationId,
      userId: userId,
      journalId: journalId,
      transactionType: 'sale_return_cogs',
      referenceType: 'sale_return',
      referenceId: saleReturn.id,
      occurredAt: saleReturn.completedAt,
      account: inventory,
      debitMinor: amount,
      creditMinor: 0,
      suffix: returnItem.id,
    );
    await _insertJournalLine(
      organizationId: organizationId,
      userId: userId,
      journalId: journalId,
      transactionType: 'sale_return_cogs',
      referenceType: 'sale_return',
      referenceId: saleReturn.id,
      occurredAt: saleReturn.completedAt,
      account: cogs,
      debitMinor: 0,
      creditMinor: amount,
      suffix: returnItem.id,
    );
  }

  Future<void> _insertJournalLine({
    required String organizationId,
    required String userId,
    required String journalId,
    required String transactionType,
    required String referenceType,
    required String referenceId,
    required DateTime occurredAt,
    required AccountingAccountRow account,
    required int debitMinor,
    required int creditMinor,
    required String suffix,
  }) =>
      _database.into(_database.accountingJournalEntries).insertOnConflictUpdate(
            AccountingJournalEntriesCompanion.insert(
              id: _uuid.v4(),
              organizationId: organizationId,
              journalId: journalId,
              accountId: account.id,
              transactionType: transactionType,
              referenceType: Value(referenceType),
              referenceId: Value(referenceId),
              debitMinor: Value(debitMinor),
              creditMinor: Value(creditMinor),
              idempotencyKey: '$journalId:${account.code}:$suffix',
              createdBy: Value(userId),
              occurredAt: occurredAt,
            ),
          );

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
      _database.into(_database.accountingJournalEntries).insertOnConflictUpdate(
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

  (String, String)? _mapping(String transactionType) =>
      switch (transactionType) {
        'sale_payment' || 'order_payment' => ('1000', '4000'),
        'customer_refund' => ('4100', '1000'),
        'purchase_payment' => ('2000', '1000'),
        'expense' => ('5100', '1000'),
        'expense_reversal' => ('1000', '5100'),
        'supplier_return_reimbursement' => ('1000', '1300'),
        'supplier_return_credit' => ('1200', '1300'),
        'order_cancelled_refund' => ('4000', '1000'),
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
