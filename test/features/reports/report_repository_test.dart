@Tags(['database'])
library;

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zaymax/core/database/app_database.dart';
import 'package:zaymax/features/reports/data/report_repository_impl.dart';
import 'package:zaymax/features/reports/domain/entities/report_entities.dart';

void main() {
  late AppDatabase db;
  late ReportRepositoryImpl reports;

  const org = 'org-1';
  const user = 'user-1';
  const branch = 'branch-1';

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    reports = ReportRepositoryImpl(db);
    await db.into(db.users).insert(
          UsersCompanion.insert(
            id: user,
            username: 'owner',
            displayName: 'Owner',
            passwordHash: 'x',
          ),
        );
    await db.into(db.organizations).insert(
          OrganizationsCompanion.insert(
            id: org,
            name: 'Test Shop',
            ownerUserId: user,
          ),
        );
    await db.into(db.branches).insert(
          BranchesCompanion.insert(
            id: branch,
            organizationId: org,
            name: 'Main',
            isMain: const Value(true),
          ),
        );
    await db.into(db.expenseCategories).insert(
          ExpenseCategoriesCompanion.insert(
            id: 'rent',
            organizationId: org,
            name: 'Rent',
          ),
        );
  });

  tearDown(() => db.close());

  test('revenue subtracts refunds and profit subtracts COGS and expenses', () async {
    final now = DateTime(2026, 12, 10, 10);
    await db.into(db.sales).insert(
          SalesCompanion.insert(
            id: 'sale-1',
            organizationId: org,
            branchId: branch,
            receiptNumber: 'ZM-1',
            subtotalMinor: 10000,
            totalMinor: 10000,
            idempotencyKey: 'sale-key',
            createdBy: user,
            completedAt: Value(now),
          ),
        );
    await db.into(db.units).insert(
          UnitsCompanion.insert(
            id: 'unit-1',
            organizationId: org,
            name: 'Piece',
            symbol: 'pcs',
          ),
        );
    await db.into(db.products).insert(
          ProductsCompanion.insert(
            id: 'product-1',
            organizationId: org,
            name: 'Shirt',
            unitId: 'unit-1',
          ),
        );
    await db.into(db.productVariants).insert(
          ProductVariantsCompanion.insert(
            id: 'variant-1',
            organizationId: org,
            productId: 'product-1',
            sku: 'SHIRT-1',
            costPriceMinor: 3000,
            sellingPriceMinor: 5000,
          ),
        );
    await db.into(db.saleItems).insert(
          SaleItemsCompanion.insert(
            id: 'sale-item-1',
            saleId: 'sale-1',
            productVariantId: 'variant-1',
            productName: 'Shirt',
            sku: 'SHIRT-1',
            quantity: 2,
            unitPriceMinor: 5000,
            unitCostMinor: 3000,
            lineTotalMinor: 10000,
          ),
        );
    await db.into(db.saleReturns).insert(
          SaleReturnsCompanion.insert(
            id: 'return-1',
            organizationId: org,
            branchId: branch,
            saleId: 'sale-1',
            returnNumber: 'RET-1',
            refundMinor: 1000,
            reason: 'Partial refund',
            idempotencyKey: 'return-key',
            createdBy: user,
            completedAt: Value(now.add(const Duration(hours: 1))),
          ),
        );
    await db.into(db.expenses).insert(
          ExpensesCompanion.insert(
            id: 'expense-1',
            organizationId: org,
            branchId: branch,
            categoryId: 'rent',
            description: 'Daily rent share',
            amountMinor: 500,
            idempotencyKey: 'expense-key',
            createdBy: user,
            incurredAt: now,
          ),
        );

    final filter = ReportFilter(
      organizationId: org,
      branchId: branch,
      from: DateTime(2026, 12, 10),
      to: DateTime(2026, 12, 11),
    );
    final revenue = await reports.revenueSummary(filter);
    final profit = await reports.profitSummary(filter);

    expect(revenue.grossRevenueMinor, 10000);
    expect(revenue.returnedMinor, 1000);
    expect(revenue.netRevenueMinor, 9000);
    expect(profit.cogsMinor, 6000);
    expect(profit.grossProfitMinor, 3000);
    expect(profit.expensesMinor, 500);
    expect(profit.netProfitMinor, 2500);
  });

  test('cash flow respects signed ledger entries', () async {
    final now = DateTime(2026, 12, 10, 9);
    for (final entry in [
      ('in', 10000),
      ('out', -3500),
    ]) {
      await db.into(db.financialTransactions).insert(
            FinancialTransactionsCompanion.insert(
              id: entry.$1,
              organizationId: org,
              branchId: const Value(branch),
              transactionType: entry.$1,
              amountMinor: entry.$2,
              idempotencyKey: entry.$1,
              occurredAt: now,
            ),
          );
    }
    final result = await reports.cashFlow(
      ReportFilter(
        organizationId: org,
        branchId: branch,
        from: DateTime(2026, 12, 10),
        to: DateTime(2026, 12, 11),
      ),
    );
    expect(result.inflowMinor, 10000);
    expect(result.outflowMinor, 3500);
    expect(result.netMinor, 6500);
  });
}
