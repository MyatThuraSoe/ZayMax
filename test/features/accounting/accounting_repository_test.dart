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
    expect(
      await database.select(database.monthlyAccountingClosures).get(),
      isEmpty,
    );
  });

  test('supplier returns balance inventory and settlement before reopen',
      () async {
    final now = DateTime.now();
    final from = DateTime(now.year, now.month - 1, 1);
    final to = DateTime(now.year, now.month, 1);
    final occurredAt = DateTime(from.year, from.month, 15);
    const branchId = 'branch-return';
    const supplierId = 'supplier-return';
    const variantId = 'variant-return';
    await database.into(database.branches).insert(
          BranchesCompanion.insert(
            id: branchId,
            organizationId: organizationId,
            name: 'Main',
            isMain: const Value(true),
          ),
        );
    await database.into(database.suppliers).insert(
          SuppliersCompanion.insert(
            id: supplierId,
            organizationId: organizationId,
            name: 'Supplier',
          ),
        );
    await database.into(database.units).insert(
          UnitsCompanion.insert(
            id: 'unit-return',
            organizationId: organizationId,
            name: 'Piece',
            symbol: 'pc',
          ),
        );
    await database.into(database.products).insert(
          ProductsCompanion.insert(
            id: 'product-return',
            organizationId: organizationId,
            name: 'Returned item',
            unitId: 'unit-return',
          ),
        );
    await database.into(database.productVariants).insert(
          ProductVariantsCompanion.insert(
            id: variantId,
            organizationId: organizationId,
            productId: 'product-return',
            sku: 'RETURN-1',
            costPriceMinor: 750,
            sellingPriceMinor: 1000,
          ),
        );

    for (final (id, total, reimbursement, settlement, unitCost, quantity) in [
      ('cash-return', 1200, 1000, 'reimbursement', 750, 2),
      ('credit-return', 800, 700, 'credit', 300, 2),
      ('no-settlement-return', 700, 0, 'none', 700, 1),
    ]) {
      await database.into(database.supplierReturns).insert(
            SupplierReturnsCompanion.insert(
              id: id,
              organizationId: organizationId,
              branchId: branchId,
              supplierId: supplierId,
              returnNumber: 'SR-$id',
              totalMinor: total,
              reimbursementMinor: Value(reimbursement),
              settlementType: Value(settlement),
              reason: 'Damaged stock',
              idempotencyKey: 'return:$id',
              createdBy: userId,
              completedAt: Value(occurredAt),
            ),
          );
      await database.into(database.supplierReturnItems).insert(
            SupplierReturnItemsCompanion.insert(
              id: 'item-$id',
              supplierReturnId: id,
              productVariantId: variantId,
              quantity: quantity,
              unitCostMinor: unitCost,
              lineTotalMinor: unitCost * quantity,
            ),
          );
      if (reimbursement > 0) {
        await database.into(database.financialTransactions).insert(
              FinancialTransactionsCompanion.insert(
                id: 'event:$id',
                organizationId: organizationId,
                branchId: const Value(branchId),
                transactionType: settlement == 'credit'
                    ? 'supplier_return_credit'
                    : 'supplier_return_reimbursement',
                referenceType: const Value('supplier_return'),
                referenceId: Value(id),
                amountMinor: reimbursement,
                idempotencyKey: 'event:$id',
                occurredAt: occurredAt,
              ),
            );
      }
    }
    await database.into(database.financialTransactions).insert(
          FinancialTransactionsCompanion.insert(
            id: 'order-refund',
            organizationId: organizationId,
            transactionType: 'order_cancelled_refund',
            amountMinor: -700,
            idempotencyKey: 'event:order-refund',
            occurredAt: occurredAt,
          ),
        );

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
    expect(
      entries.fold<int>(0, (total, entry) => total + entry.debitMinor),
      entries.fold<int>(0, (total, entry) => total + entry.creditMinor),
    );
    final cashReturn =
        entries.where((entry) => entry.referenceId == 'cash-return').toList();
    expect(cashReturn, hasLength(3));
    expect(
      cashReturn
          .singleWhere((entry) => entry.letCode(codeById) == '1000')
          .debitMinor,
      1000,
    );
    expect(
      cashReturn
          .singleWhere((entry) => entry.letCode(codeById) == '5300')
          .debitMinor,
      500,
    );
    expect(
      cashReturn
          .singleWhere((entry) => entry.creditMinor > 0)
          .letCode(codeById),
      '1300',
    );
    expect(
      cashReturn.singleWhere((entry) => entry.creditMinor > 0).creditMinor,
      1500,
    );

    final creditReturn =
        entries.where((entry) => entry.referenceId == 'credit-return').toList();
    expect(creditReturn, hasLength(3));
    expect(
      creditReturn
          .singleWhere((entry) => entry.debitMinor > 0)
          .letCode(codeById),
      '1200',
    );
    expect(
      creditReturn.singleWhere((entry) => entry.debitMinor > 0).debitMinor,
      700,
    );
    expect(
      creditReturn
          .singleWhere((entry) => entry.letCode(codeById) == '5300')
          .creditMinor,
      100,
    );
    expect(
      creditReturn
          .singleWhere((entry) => entry.letCode(codeById) == '1300')
          .creditMinor,
      600,
    );

    final noSettlementReturn = entries
        .where((entry) => entry.referenceId == 'no-settlement-return')
        .toList();
    expect(noSettlementReturn, hasLength(2));
    expect(
      noSettlementReturn
          .singleWhere((entry) => entry.debitMinor > 0)
          .letCode(codeById),
      '5300',
    );
    expect(
      noSettlementReturn
          .singleWhere((entry) => entry.creditMinor > 0)
          .letCode(codeById),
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
      '2200',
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

  test('sales, returns, collections, and order deposits post balanced entries',
      () async {
    final now = DateTime.now();
    final from = DateTime(now.year, now.month - 1, 1);
    final to = DateTime(now.year, now.month, 1);
    final occurredAt = DateTime(from.year, from.month, 15);
    const branchId = 'branch-1';
    await database.into(database.branches).insert(
          BranchesCompanion.insert(
            id: branchId,
            organizationId: organizationId,
            name: 'Main',
            isMain: const Value(true),
          ),
        );
    await database.into(database.sales).insert(
          SalesCompanion.insert(
            id: 'sale-direct',
            organizationId: organizationId,
            branchId: branchId,
            receiptNumber: 'RCP-1',
            subtotalMinor: 10000,
            taxMinor: const Value(1000),
            totalMinor: 11000,
            amountPaidMinor: 5000,
            idempotencyKey: 'sale-key-1',
            createdBy: userId,
            completedAt: Value(occurredAt),
          ),
        );
    await database.into(database.sales).insert(
          SalesCompanion.insert(
            id: 'sale-from-order',
            organizationId: organizationId,
            branchId: branchId,
            receiptNumber: 'RCP-2',
            subtotalMinor: 10000,
            totalMinor: 10000,
            amountPaidMinor: 10000,
            idempotencyKey: 'order:order-1',
            createdBy: userId,
            completedAt: Value(occurredAt),
          ),
        );
    await database.into(database.saleReturns).insert(
          SaleReturnsCompanion.insert(
            id: 'sale-return-1',
            organizationId: organizationId,
            branchId: branchId,
            saleId: 'sale-direct',
            returnNumber: 'RET-1',
            refundMinor: 5500,
            taxRefundMinor: const Value(500),
            reason: 'Partial return',
            idempotencyKey: 'return-key-1',
            createdBy: userId,
            completedAt: Value(occurredAt),
          ),
        );
    for (final (id, type, amount) in [
      ('sale-payment-1', 'sale_payment', 5000),
      ('customer-payment-1', 'customer_payment', 2000),
      ('order-payment-1', 'order_payment', 10000),
      ('customer-refund-1', 'customer_refund', -5500),
    ]) {
      await database.into(database.financialTransactions).insert(
            FinancialTransactionsCompanion.insert(
              id: id,
              organizationId: organizationId,
              branchId: const Value(branchId),
              transactionType: type,
              amountMinor: amount,
              idempotencyKey: 'event:$id',
              occurredAt: occurredAt,
            ),
          );
    }

    final result = await accounting.closeMonth(
      organizationId: organizationId,
      userId: userId,
      from: from,
      to: to,
    );
    expect(result, isA<Success<void>>());

    final rows = await database.select(database.accountingJournalEntries).get();
    final accounts = await database.select(database.accountingAccounts).get();
    final codeById = {for (final account in accounts) account.id: account.code};
    final directSale = rows.where((row) => row.journalId == 'sale:sale-direct');
    expect(directSale, hasLength(4));
    expect(
      directSale.singleWhere((row) => row.debitMinor == 5000).letCode(codeById),
      '1000',
    );
    expect(
      directSale.singleWhere((row) => row.debitMinor == 6000).letCode(codeById),
      '1100',
    );
    expect(
      directSale
          .singleWhere((row) => row.creditMinor == 10000)
          .letCode(codeById),
      '4000',
    );
    expect(
      directSale
          .singleWhere((row) => row.creditMinor == 1000)
          .letCode(codeById),
      '2100',
    );

    final orderSale =
        rows.where((row) => row.journalId == 'sale:sale-from-order');
    expect(orderSale, hasLength(2));
    expect(
      orderSale.singleWhere((row) => row.debitMinor > 0).letCode(codeById),
      '2200',
    );
    expect(
      orderSale.singleWhere((row) => row.creditMinor > 0).letCode(codeById),
      '4000',
    );
    final returnEntries = rows.where(
      (row) => row.journalId == 'sale_return:sale-return-1',
    );
    expect(returnEntries, hasLength(3));
    expect(
      returnEntries
          .singleWhere((row) => row.debitMinor == 5000)
          .letCode(codeById),
      '4100',
    );
    expect(
      returnEntries
          .singleWhere((row) => row.debitMinor == 500)
          .letCode(codeById),
      '2100',
    );
    expect(
      returnEntries.singleWhere((row) => row.creditMinor > 0).letCode(codeById),
      '1000',
    );
    final orderPayment = rows.where(
      (row) => row.transactionType == 'order_payment',
    );
    expect(orderPayment, hasLength(2));
    expect(
      orderPayment.singleWhere((row) => row.debitMinor > 0).letCode(codeById),
      '1000',
    );
    expect(
      orderPayment.singleWhere((row) => row.creditMinor > 0).letCode(codeById),
      '2200',
    );
    final customerPayment = rows.where(
      (row) => row.transactionType == 'customer_payment',
    );
    expect(customerPayment, hasLength(2));
    expect(
      customerPayment
          .singleWhere((row) => row.debitMinor > 0)
          .letCode(codeById),
      '1000',
    );
    expect(
      customerPayment
          .singleWhere((row) => row.creditMinor > 0)
          .letCode(codeById),
      '1100',
    );

    final summary = await accounting.monthlySummary(
      organizationId: organizationId,
      from: from,
      to: to,
    );
    expect(summary.debitMinor, summary.creditMinor);
    expect(rows, hasLength(13));
    expect(
      await accounting.closeMonth(
        organizationId: organizationId,
        userId: userId,
        from: from,
        to: to,
      ),
      isA<Success<void>>(),
    );
    expect(
      await database.select(database.accountingJournalEntries).get(),
      hasLength(13),
    );

    expect(
      await accounting.reopenMonth(
        organizationId: organizationId,
        userId: userId,
        from: from,
        to: to,
      ),
      isA<Success<void>>(),
    );
    expect(
      await accounting.closeMonth(
        organizationId: organizationId,
        userId: userId,
        from: from,
        to: to,
      ),
      isA<Success<void>>(),
    );
    expect(
      await database.select(database.accountingJournalEntries).get(),
      hasLength(13),
    );
  });
}

extension on AccountingJournalEntryRow {
  String letCode(Map<String, String> codeById) => codeById[accountId]!;
}
