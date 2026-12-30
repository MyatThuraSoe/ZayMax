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

  test('revenue subtracts refunds and profit subtracts COGS and expenses',
      () async {
    final now = DateTime(2026, 12, 10, 10);
    await db.into(db.sales).insert(
          SalesCompanion.insert(
            id: 'sale-1',
            organizationId: org,
            branchId: branch,
            receiptNumber: 'ZM-1',
            subtotalMinor: 10000,
            totalMinor: 10000,
            amountPaidMinor: 10000,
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
            completedAt: Value(now.add(const Duration(days: 1))),
          ),
        );
    await db.into(db.saleReturnItems).insert(
          SaleReturnItemsCompanion.insert(
            id: 'return-item-1',
            saleReturnId: 'return-1',
            saleItemId: 'sale-item-1',
            quantity: 1,
            refundMinor: 1000,
            restockable: true,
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
      to: DateTime(2026, 12, 12),
    );
    final revenue = await reports.revenueSummary(filter);
    final profit = await reports.profitSummary(filter);

    expect(revenue.grossRevenueMinor, 10000);
    expect(revenue.returnedMinor, 1000);
    expect(revenue.netRevenueMinor, 9000);
    expect(profit.cogsMinor, 3000);
    expect(profit.grossProfitMinor, 6000);
    expect(profit.expensesMinor, 500);
    expect(profit.netProfitMinor, 5500);
    final netProduct = await reports.topProducts(filter);
    expect(netProduct, hasLength(1));
    expect(netProduct.single.quantitySold, 1);
    expect(netProduct.single.revenueMinor, 9000);
    expect(netProduct.single.grossProfitMinor, 6000);

    final returnPeriodProfit = await reports.profitSummary(
      ReportFilter(
        organizationId: org,
        branchId: branch,
        from: DateTime(2026, 12, 11),
        to: DateTime(2026, 12, 12),
      ),
    );
    expect(returnPeriodProfit.netRevenueMinor, -1000);
    expect(returnPeriodProfit.cogsMinor, -3000);
    expect(returnPeriodProfit.grossProfitMinor, 2000);
    final returnPeriodProduct = await reports.topProducts(
      ReportFilter(
        organizationId: org,
        branchId: branch,
        from: DateTime(2026, 12, 11),
        to: DateTime(2026, 12, 12),
      ),
    );
    expect(returnPeriodProduct, hasLength(1));
    expect(returnPeriodProduct.single.quantitySold, -1);
    expect(returnPeriodProduct.single.revenueMinor, -1000);
    expect(returnPeriodProduct.single.grossProfitMinor, 2000);

    final trend = await reports.dailySalesTrend(filter);
    expect(trend, hasLength(2));
    expect(trend[0].date, DateTime(2026, 12, 10));
    expect(trend[0].revenueMinor, 10000);
    expect(trend[1].date, DateTime(2026, 12, 11));
    expect(trend[1].revenueMinor, -1000);
  });

  test('daily trend and top products aggregate sales in SQL', () async {
    await db.into(db.units).insert(
          UnitsCompanion.insert(
            id: 'aggregate-unit',
            organizationId: org,
            name: 'Piece',
            symbol: 'pcs',
          ),
        );
    await db.into(db.products).insert(
          ProductsCompanion.insert(
            id: 'aggregate-product',
            organizationId: org,
            name: 'Notebook',
            unitId: 'aggregate-unit',
          ),
        );
    await db.into(db.productVariants).insert(
          ProductVariantsCompanion.insert(
            id: 'aggregate-variant',
            organizationId: org,
            productId: 'aggregate-product',
            sku: 'NOTE-A5',
            sellingPriceMinor: 5000,
            costPriceMinor: 3000,
          ),
        );
    final saleTimes = [
      DateTime(2026, 12, 10, 9),
      DateTime(2026, 12, 10, 17),
    ];
    for (var index = 0; index < saleTimes.length; index++) {
      await db.into(db.sales).insert(
            SalesCompanion.insert(
              id: 'aggregate-sale-$index',
              organizationId: org,
              branchId: branch,
              receiptNumber: 'AGG-$index',
              subtotalMinor: index == 0 ? 10000 : 15000,
              discountMinor: index == 0 ? const Value(1000) : const Value(0),
              totalMinor: index == 0 ? 9000 : 15000,
              amountPaidMinor: index == 0 ? 9000 : 15000,
              idempotencyKey: 'aggregate-key-$index',
              createdBy: user,
              completedAt: Value(saleTimes[index]),
            ),
          );
      await db.into(db.saleItems).insert(
            SaleItemsCompanion.insert(
              id: 'aggregate-item-$index',
              saleId: 'aggregate-sale-$index',
              productVariantId: 'aggregate-variant',
              productName: 'Notebook',
              variantName: const Value('A5'),
              sku: 'NOTE-A5',
              quantity: index == 0 ? 2 : 3,
              unitPriceMinor: 5000,
              unitCostMinor: 3000,
              lineDiscountMinor:
                  index == 0 ? const Value(1000) : const Value(0),
              lineTotalMinor: index == 0 ? 10000 : 15000,
            ),
          );
    }

    final filter = ReportFilter(
      organizationId: org,
      branchId: branch,
      from: DateTime(2026, 12, 10),
      to: DateTime(2026, 12, 11),
    );
    final trend = await reports.dailySalesTrend(filter);
    final products = await reports.topProducts(filter);

    expect(trend, hasLength(1));
    expect(trend.single.date, DateTime(2026, 12, 10));
    expect(trend.single.revenueMinor, 24000);
    expect(trend.single.transactionCount, 2);
    expect(products, hasLength(1));
    expect(products.single.displayName, 'Notebook · A5');
    expect(products.single.quantitySold, 5);
    expect(products.single.revenueMinor, 24000);
    expect(products.single.grossProfitMinor, 9000);
  });

  test('reported revenue excludes tax and groups epoch dates correctly',
      () async {
    final completedAt = DateTime(2026, 12, 10, 12);
    await db.into(db.sales).insert(
          SalesCompanion.insert(
            id: 'taxed-sale',
            organizationId: org,
            branchId: branch,
            receiptNumber: 'TAX-1',
            subtotalMinor: 10000,
            taxMinor: const Value(1000),
            totalMinor: 11000,
            amountPaidMinor: 11000,
            idempotencyKey: 'taxed-sale-key',
            createdBy: user,
            completedAt: Value(completedAt),
          ),
        );
    await db.into(db.saleReturns).insert(
          SaleReturnsCompanion.insert(
            id: 'taxed-return',
            organizationId: org,
            branchId: branch,
            saleId: 'taxed-sale',
            returnNumber: 'TAX-RETURN-1',
            refundMinor: 5500,
            taxRefundMinor: const Value(500),
            reason: 'Partial return',
            idempotencyKey: 'taxed-return-key',
            createdBy: user,
            completedAt: Value(completedAt.add(const Duration(hours: 1))),
          ),
        );
    final filter = ReportFilter(
      organizationId: org,
      branchId: branch,
      from: DateTime(2026, 12, 10),
      to: DateTime(2026, 12, 11),
    );

    final summary = await reports.revenueSummary(filter);
    final trend = await reports.dailySalesTrend(filter);
    expect(summary.grossRevenueMinor, 10000);
    expect(summary.returnedMinor, 5000);
    expect(summary.netRevenueMinor, 5000);
    expect(trend, hasLength(1));
    expect(trend.single.date, DateTime(2026, 12, 10));
    expect(trend.single.revenueMinor, 5000);
  });

  test('CSV can omit profit and inventory cost details by permission',
      () async {
    final csv = await reports.exportCsv(
      ReportFilter(
        organizationId: org,
        branchId: branch,
        from: DateTime(2026, 12, 1),
        to: DateTime(2027, 1, 1),
      ),
      includeProfit: false,
      includeInventoryValuation: false,
    );

    expect(csv, isNot(contains('profit,')));
    expect(csv, isNot(contains('inventory_valuation,')));
    expect(csv, contains('revenue,net,'));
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
