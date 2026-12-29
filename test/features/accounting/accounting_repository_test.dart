@Tags(['database'])
library;

import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zaymax/core/database/app_database.dart';
import 'package:zaymax/core/utils/result.dart';
import 'package:zaymax/features/accounting/data/accounting_repository_impl.dart';

void main() {
  late AppDatabase database;
  late AccountingRepositoryImpl accounting;

  const organizationId = 'org-1';
  const userId = 'user-1';

  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    accounting = AccountingRepositoryImpl(database);
    await database.into(database.users).insert(
          UsersCompanion.insert(
            id: userId,
            username: 'owner',
            displayName: 'Owner',
            passwordHash: 'x',
          ),
        );
    await database.into(database.organizations).insert(
          OrganizationsCompanion.insert(
            id: organizationId,
            name: 'Shop',
            ownerUserId: userId,
          ),
        );
    await database.into(database.memberships).insert(
          MembershipsCompanion.insert(
            id: 'membership-owner',
            userId: userId,
            organizationId: organizationId,
            isOwner: const Value(true),
          ),
        );
  });

  tearDown(() => database.close());

  test('cannot close the current accounting month', () async {
    final now = DateTime.now();
    final from = DateTime(now.year, now.month, 1);
    final to = DateTime(now.year, now.month + 1, 1);

    final result = await accounting.closeMonth(
      organizationId: organizationId,
      userId: userId,
      from: from,
      to: to,
    );

    expect(result, isA<FailureResult<void>>());
    expect(
      (result as FailureResult<void>).failure.message,
      contains('current or a future month'),
    );
    expect(await database.select(database.monthlyAccountingClosures).get(),
        isEmpty);
  });

  test('supplier return journals credit inventory and periods can be reopened',
      () async {
    final now = DateTime.now();
    final from = DateTime(now.year, now.month - 1, 1);
    final to = DateTime(now.year, now.month, 1);
    final occurredAt = DateTime(from.year, from.month, 15);
    for (final (id, type, amount) in [
      ('reimbursement', 'supplier_return_reimbursement', 1000),
      ('supplier-credit', 'supplier_return_credit', 500),
      ('order-refund', 'order_cancelled_refund', -700),
    ]) {
      await database.into(database.financialTransactions).insert(
            FinancialTransactionsCompanion.insert(
              id: id,
              organizationId: organizationId,
              transactionType: type,
              amountMinor: amount,
              idempotencyKey: 'event:$id',
              occurredAt: occurredAt,
            ),
          );
    }

    expect(
      await accounting.closeMonth(
        organizationId: organizationId,
        userId: userId,
        from: from,
        to: to,
      ),
      isA<Success<void>>(),
    );

    final entries =
        await database.select(database.accountingJournalEntries).get();
    final accounts = await database.select(database.accountingAccounts).get();
    final codeById = {for (final account in accounts) account.id: account.code};
    final reimbursement = entries
        .where(
            (entry) => entry.transactionType == 'supplier_return_reimbursement')
        .toList();
    expect(reimbursement, hasLength(2));
    expect(
      reimbursement
          .singleWhere((entry) => entry.debitMinor > 0)
          .letCode(codeById),
      '1000',
    );
    expect(
      reimbursement
          .singleWhere((entry) => entry.creditMinor > 0)
          .letCode(codeById),
      '1300',
    );
    final credit = entries
        .where((entry) => entry.transactionType == 'supplier_return_credit')
        .toList();
    expect(credit, hasLength(2));
    expect(
      credit.singleWhere((entry) => entry.debitMinor > 0).letCode(codeById),
      '1200',
    );
    expect(
      credit.singleWhere((entry) => entry.creditMinor > 0).letCode(codeById),
      '1300',
    );
    final orderRefund = entries
        .where((entry) => entry.transactionType == 'order_cancelled_refund')
        .toList();
    expect(orderRefund, hasLength(2));
    expect(
      orderRefund
          .singleWhere((entry) => entry.debitMinor > 0)
          .letCode(codeById),
      '4000',
    );
    expect(
      orderRefund
          .singleWhere((entry) => entry.creditMinor > 0)
          .letCode(codeById),
      '1000',
    );

    expect(
      await accounting.isMonthClosed(
        organizationId: organizationId,
        from: from,
        to: to,
      ),
      isTrue,
    );
    final closedAuditEvents = await (database.select(database.auditEvents)
          ..where((row) => row.action.equals('accounting_period.closed')))
        .get();
    expect(closedAuditEvents, hasLength(1));
    expect(closedAuditEvents.single.entityId, isNotEmpty);
    expect(
      await accounting.reopenMonth(
        organizationId: organizationId,
        userId: userId,
        from: from,
        to: to,
      ),
      isA<Success<void>>(),
    );
    final closure =
        await database.select(database.monthlyAccountingClosures).getSingle();
    expect(closure.status, 'reopened');
    expect(closure.reopenedBy, userId);
    expect(closure.reopenedAt, isNotNull);
    final reopenedAuditEvents = await (database.select(database.auditEvents)
          ..where((row) => row.action.equals('accounting_period.reopened')))
        .get();
    expect(reopenedAuditEvents, hasLength(1));
    expect(reopenedAuditEvents.single.entityId, closure.id);
    expect(
      await accounting.isMonthClosed(
        organizationId: organizationId,
        from: from,
        to: to,
      ),
      isFalse,
    );
    await database.requireAccountingPeriodOpen(
      organizationId: organizationId,
      occurredAt: occurredAt,
    );
  });
}

extension on AccountingJournalEntryRow {
  String letCode(Map<String, String> codeById) => codeById[accountId]!;
}
