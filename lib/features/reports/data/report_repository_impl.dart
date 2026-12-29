import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../domain/entities/report_entities.dart';
import '../domain/repositories/report_repository.dart';

class ReportRepositoryImpl implements ReportRepository {
  ReportRepositoryImpl(this._db);
  final AppDatabase _db;

  @override
  Future<RevenueSummary> revenueSummary(ReportFilter filter) async {
    final salesTotalExpr = _db.sales.totalMinor.sum();
    final salesCountExpr = _db.sales.id.count();
    final salesQuery = _db.selectOnly(_db.sales)
      ..addColumns([salesTotalExpr, salesCountExpr])
      ..where(
        _db.sales.organizationId.equals(filter.organizationId) &
            _db.sales.status
                .isIn(['completed', 'partially_returned', 'returned']) &
            _db.sales.completedAt.isBiggerOrEqualValue(filter.from) &
            _db.sales.completedAt.isSmallerThanValue(filter.to),
      );
    if (filter.branchId != null) {
      salesQuery.where(_db.sales.branchId.equals(filter.branchId!));
    }
    final salesRow = await salesQuery.getSingle();
    final grossRevenue = salesRow.read(salesTotalExpr) ?? 0;
    final txCount = salesRow.read(salesCountExpr) ?? 0;

    final returnsTotalExpr = _db.saleReturns.refundMinor.sum();
    final returnsCountExpr = _db.saleReturns.id.count();
    final returnsQuery = _db.selectOnly(_db.saleReturns)
      ..addColumns([returnsTotalExpr, returnsCountExpr])
      ..where(
        _db.saleReturns.organizationId.equals(filter.organizationId) &
            _db.saleReturns.completedAt.isBiggerOrEqualValue(filter.from) &
            _db.saleReturns.completedAt.isSmallerThanValue(filter.to),
      );
    if (filter.branchId != null) {
      returnsQuery.where(_db.saleReturns.branchId.equals(filter.branchId!));
    }
    final returnsRow = await returnsQuery.getSingle();
    final returned = returnsRow.read(returnsTotalExpr) ?? 0;
    final returnCount = returnsRow.read(returnsCountExpr) ?? 0;

    return RevenueSummary(
      grossRevenueMinor: grossRevenue,
      returnedMinor: returned,
      netRevenueMinor: grossRevenue - returned,
      transactionCount: txCount,
      returnCount: returnCount,
    );
  }

  @override
  Future<ProfitSummary> profitSummary(ReportFilter filter) async {
    final revenue = await revenueSummary(filter);

    // COGS = sum of (unit_cost * quantity) for completed sales items in range.
    final cogsQuery = _db.select(_db.saleItems).join([
      innerJoin(
        _db.sales,
        _db.sales.id.equalsExp(_db.saleItems.saleId),
      ),
    ])
      ..where(
        _db.sales.organizationId.equals(filter.organizationId) &
            _db.sales.status
                .isIn(['completed', 'partially_returned', 'returned']) &
            _db.sales.completedAt.isBiggerOrEqualValue(filter.from) &
            _db.sales.completedAt.isSmallerThanValue(filter.to),
      );
    if (filter.branchId != null) {
      cogsQuery.where(_db.sales.branchId.equals(filter.branchId!));
    }
    final saleItems = await cogsQuery.get();
    var cogsMinor = 0;
    for (final row in saleItems) {
      final item = row.readTable(_db.saleItems);
      cogsMinor += item.unitCostMinor * item.quantity;
    }

    // Adjust COGS for returned items (restockable returns reduce COGS).
    final returnItemsQuery = _db.select(_db.saleReturnItems).join([
      innerJoin(
        _db.saleReturns,
        _db.saleReturns.id.equalsExp(_db.saleReturnItems.saleReturnId),
      ),
      innerJoin(
        _db.saleItems,
        _db.saleItems.id.equalsExp(_db.saleReturnItems.saleItemId),
      ),
    ])
      ..where(
        _db.saleReturns.organizationId.equals(filter.organizationId) &
            _db.saleReturnItems.restockable.equals(true) &
            _db.saleReturns.completedAt.isBiggerOrEqualValue(filter.from) &
            _db.saleReturns.completedAt.isSmallerThanValue(filter.to),
      );
    if (filter.branchId != null) {
      returnItemsQuery.where(_db.saleReturns.branchId.equals(filter.branchId!));
    }
    final returnItems = await returnItemsQuery.get();
    for (final row in returnItems) {
      final item = row.readTable(_db.saleReturnItems);
      final saleItem = row.readTable(_db.saleItems);
      cogsMinor -= saleItem.unitCostMinor * item.quantity;
    }

    // Expenses in range.
    final expensesExpr = _db.expenses.amountMinor.sum();
    final expensesQuery = _db.selectOnly(_db.expenses)
      ..addColumns([expensesExpr])
      ..where(
        _db.expenses.organizationId.equals(filter.organizationId) &
            _db.expenses.deletedAt.isNull() &
            _db.expenses.incurredAt.isBiggerOrEqualValue(filter.from) &
            _db.expenses.incurredAt.isSmallerThanValue(filter.to),
      );
    if (filter.branchId != null) {
      expensesQuery.where(_db.expenses.branchId.equals(filter.branchId!));
    }
    final expensesRow = await expensesQuery.getSingle();
    final expensesMinor = expensesRow.read(expensesExpr) ?? 0;

    final grossProfit = revenue.netRevenueMinor - cogsMinor;
    return ProfitSummary(
      netRevenueMinor: revenue.netRevenueMinor,
      cogsMinor: cogsMinor,
      grossProfitMinor: grossProfit,
      expensesMinor: expensesMinor,
      netProfitMinor: grossProfit - expensesMinor,
    );
  }

  @override
  Future<List<DailySalesPoint>> dailySalesTrend(ReportFilter filter) async {
    final rows = await (_db.select(_db.sales)
          ..where(
            (s) =>
                s.organizationId.equals(filter.organizationId) &
                s.status.isIn(['completed', 'partially_returned', 'returned']) &
                s.completedAt.isBiggerOrEqualValue(filter.from) &
                s.completedAt.isSmallerThanValue(filter.to),
          )
          ..orderBy([(s) => OrderingTerm.asc(s.completedAt)]))
        .get();

    final map = <DateTime, _DailyAcc>{};
    for (final row in rows) {
      if (filter.branchId != null && row.branchId != filter.branchId) continue;
      final day = DateTime(
        row.completedAt!.year,
        row.completedAt!.month,
        row.completedAt!.day,
      );
      final acc = map.putIfAbsent(day, () => _DailyAcc());
      acc.revenue += row.totalMinor;
      acc.count++;
    }
    return [
      for (final entry in map.entries)
        DailySalesPoint(
          date: entry.key,
          revenueMinor: entry.value.revenue,
          transactionCount: entry.value.count,
        ),
    ];
  }

  @override
  Future<List<TopProduct>> topProducts(
    ReportFilter filter, {
    int limit = 10,
  }) async {
    final rows = await (_db.select(_db.saleItems).join([
      innerJoin(
        _db.sales,
        _db.sales.id.equalsExp(_db.saleItems.saleId),
      ),
    ])
          ..where(
            _db.sales.organizationId.equals(filter.organizationId) &
                _db.sales.status
                    .isIn(['completed', 'partially_returned', 'returned']) &
                _db.sales.completedAt.isBiggerOrEqualValue(filter.from) &
                _db.sales.completedAt.isSmallerThanValue(filter.to),
          )
          ..orderBy([OrderingTerm.asc(_db.sales.completedAt)]))
        .get();

    // Aggregate in Dart — SQLite group-by with computed columns is awkward in Drift.
    final map = <String, _ProductAcc>{};
    for (final row in rows) {
      final sale = row.readTable(_db.sales);
      if (filter.branchId != null && sale.branchId != filter.branchId) continue;
      final item = row.readTable(_db.saleItems);
      final acc = map.putIfAbsent(
        item.productVariantId,
        () => _ProductAcc(
          variantId: item.productVariantId,
          displayName: item.variantName != null && item.variantName!.isNotEmpty
              ? '${item.productName} · ${item.variantName}'
              : item.productName,
          sku: item.sku,
        ),
      );
      final netLineTotal = item.lineTotalMinor - item.lineDiscountMinor;
      acc.qty += item.quantity;
      acc.revenue += netLineTotal;
      acc.profit += netLineTotal - item.unitCostMinor * item.quantity;
    }
    final sorted = map.values.toList()
      ..sort((a, b) => b.revenue.compareTo(a.revenue));
    return sorted.take(limit).map((acc) => acc.toEntity()).toList();
  }

  @override
  Future<List<ExpenseSummaryByCategory>> expensesByCategory(
    ReportFilter filter,
  ) async {
    final rows = await (_db.select(_db.expenses).join([
      innerJoin(
        _db.expenseCategories,
        _db.expenseCategories.id.equalsExp(_db.expenses.categoryId),
      ),
    ])
          ..where(
            _db.expenses.organizationId.equals(filter.organizationId) &
                _db.expenses.deletedAt.isNull() &
                _db.expenses.incurredAt.isBiggerOrEqualValue(filter.from) &
                _db.expenses.incurredAt.isSmallerThanValue(filter.to),
          ))
        .get();

    final map = <String, int>{};
    for (final row in rows) {
      final expense = row.readTable(_db.expenses);
      if (filter.branchId != null && expense.branchId != filter.branchId) {
        continue;
      }
      final cat = row.readTable(_db.expenseCategories).name;
      map[cat] = (map[cat] ?? 0) + expense.amountMinor;
    }
    return [
      for (final entry in map.entries)
        ExpenseSummaryByCategory(
          categoryName: entry.key,
          totalMinor: entry.value,
        ),
    ]..sort((a, b) => b.totalMinor.compareTo(a.totalMinor));
  }

  @override
  Future<CashFlowSummary> cashFlow(ReportFilter filter) async {
    final rows = await (_db.select(_db.financialTransactions)
          ..where(
            (t) =>
                t.organizationId.equals(filter.organizationId) &
                t.occurredAt.isBiggerOrEqualValue(filter.from) &
                t.occurredAt.isSmallerThanValue(filter.to),
          ))
        .get();

    var inflow = 0;
    var outflow = 0;
    for (final row in rows) {
      if (filter.branchId != null && row.branchId != filter.branchId) continue;
      if (row.transactionType == 'supplier_return_credit') continue;
      if (row.amountMinor >= 0) {
        inflow += row.amountMinor;
      } else {
        outflow += row.amountMinor.abs();
      }
    }
    return CashFlowSummary(
      inflowMinor: inflow,
      outflowMinor: outflow,
      netMinor: inflow - outflow,
    );
  }

  @override
  Future<List<InventoryValuationItem>> inventoryValuation({
    required String organizationId,
    required String branchId,
  }) async {
    final rows = await (_db.select(_db.inventoryLevels).join([
      innerJoin(
        _db.productVariants,
        _db.productVariants.id.equalsExp(_db.inventoryLevels.productVariantId),
      ),
      innerJoin(
        _db.products,
        _db.products.id.equalsExp(_db.productVariants.productId),
      ),
    ])
          ..where(
            _db.inventoryLevels.organizationId.equals(organizationId) &
                _db.inventoryLevels.branchId.equals(branchId) &
                _db.inventoryLevels.quantityOnHand.isBiggerThanValue(0),
          )
          ..orderBy([OrderingTerm.asc(_db.products.name)]))
        .get();

    return rows.map((row) {
      final level = row.readTable(_db.inventoryLevels);
      final variant = row.readTable(_db.productVariants);
      final product = row.readTable(_db.products);
      final displayName = variant.name != null && variant.name!.isNotEmpty
          ? '${product.name} · ${variant.name}'
          : product.name;
      final totalValue = variant.costPriceMinor * level.quantityOnHand;
      return InventoryValuationItem(
        variantId: variant.id,
        displayName: displayName,
        sku: variant.sku,
        quantityOnHand: level.quantityOnHand,
        unitCostMinor: variant.costPriceMinor,
        totalValueMinor: totalValue,
      );
    }).toList();
  }

  @override
  Future<List<BranchPerformance>> branchPerformance(ReportFilter filter) async {
    final branchRows = await (_db.select(_db.branches)
          ..where(
            (b) =>
                b.organizationId.equals(filter.organizationId) &
                b.isActive.equals(true) &
                b.deletedAt.isNull(),
          ))
        .get();

    final result = <BranchPerformance>[];
    for (final branch in branchRows) {
      final branchFilter = ReportFilter(
        organizationId: filter.organizationId,
        from: filter.from,
        to: filter.to,
        branchId: branch.id,
      );
      final rev = await revenueSummary(branchFilter);
      final expExpr = _db.expenses.amountMinor.sum();
      final expQ = _db.selectOnly(_db.expenses)
        ..addColumns([expExpr])
        ..where(
          _db.expenses.organizationId.equals(filter.organizationId) &
              _db.expenses.branchId.equals(branch.id) &
              _db.expenses.deletedAt.isNull() &
              _db.expenses.incurredAt.isBiggerOrEqualValue(filter.from) &
              _db.expenses.incurredAt.isSmallerThanValue(filter.to),
        );
      final expRow = await expQ.getSingle();
      result.add(
        BranchPerformance(
          branchId: branch.id,
          branchName: branch.name,
          revenueMinor: rev.netRevenueMinor,
          transactionCount: rev.transactionCount,
          expensesMinor: expRow.read(expExpr) ?? 0,
        ),
      );
    }
    result.sort((a, b) => b.revenueMinor.compareTo(a.revenueMinor));
    return result;
  }

  @override
  Future<String> exportCsv(ReportFilter filter) async {
    final revenue = await revenueSummary(filter);
    final profit = await profitSummary(filter);
    final sales = await dailySalesTrend(filter);
    final products = await topProducts(filter);
    final expenses = await expensesByCategory(filter);
    final cashFlowSummary = await cashFlow(filter);
    final branches = await branchPerformance(
      ReportFilter(
        organizationId: filter.organizationId,
        from: filter.from,
        to: filter.to,
      ),
    );
    final valuation = filter.branchId == null
        ? const <InventoryValuationItem>[]
        : await inventoryValuation(
            organizationId: filter.organizationId,
            branchId: filter.branchId!,
          );

    final rows = <List<Object?>>[
      [
        'section',
        'name',
        'from',
        'to',
        'amount_minor',
        'quantity',
        'transactions',
      ],
      [
        'revenue',
        'gross',
        filter.from.toIso8601String(),
        filter.to.toIso8601String(),
        revenue.grossRevenueMinor,
        null,
        revenue.transactionCount,
      ],
      [
        'revenue',
        'returned',
        filter.from.toIso8601String(),
        filter.to.toIso8601String(),
        revenue.returnedMinor,
        null,
        revenue.returnCount,
      ],
      [
        'revenue',
        'net',
        filter.from.toIso8601String(),
        filter.to.toIso8601String(),
        revenue.netRevenueMinor,
        null,
        revenue.transactionCount,
      ],
      [
        'profit',
        'cogs',
        filter.from.toIso8601String(),
        filter.to.toIso8601String(),
        profit.cogsMinor,
        null,
        null,
      ],
      [
        'profit',
        'gross',
        filter.from.toIso8601String(),
        filter.to.toIso8601String(),
        profit.grossProfitMinor,
        null,
        null,
      ],
      [
        'profit',
        'expenses',
        filter.from.toIso8601String(),
        filter.to.toIso8601String(),
        profit.expensesMinor,
        null,
        null,
      ],
      [
        'profit',
        'net',
        filter.from.toIso8601String(),
        filter.to.toIso8601String(),
        profit.netProfitMinor,
        null,
        null,
      ],
      [
        'cash_flow',
        'inflow',
        filter.from.toIso8601String(),
        filter.to.toIso8601String(),
        cashFlowSummary.inflowMinor,
        null,
        null,
      ],
      [
        'cash_flow',
        'outflow',
        filter.from.toIso8601String(),
        filter.to.toIso8601String(),
        cashFlowSummary.outflowMinor,
        null,
        null,
      ],
      [
        'cash_flow',
        'net',
        filter.from.toIso8601String(),
        filter.to.toIso8601String(),
        cashFlowSummary.netMinor,
        null,
        null,
      ],
      for (final point in sales)
        [
          'daily_sales',
          point.date.toIso8601String(),
          filter.from.toIso8601String(),
          filter.to.toIso8601String(),
          point.revenueMinor,
          null,
          point.transactionCount,
        ],
      for (final product in products)
        [
          'top_product',
          product.displayName,
          filter.from.toIso8601String(),
          filter.to.toIso8601String(),
          product.revenueMinor,
          product.quantitySold,
          null,
        ],
      for (final expense in expenses)
        [
          'expense_category',
          expense.categoryName,
          filter.from.toIso8601String(),
          filter.to.toIso8601String(),
          expense.totalMinor,
          null,
          null,
        ],
      for (final item in valuation)
        [
          'inventory_valuation',
          item.displayName,
          filter.from.toIso8601String(),
          filter.to.toIso8601String(),
          item.totalValueMinor,
          item.quantityOnHand,
          null,
        ],
      for (final branch in branches)
        [
          'branch_performance',
          branch.branchName,
          filter.from.toIso8601String(),
          filter.to.toIso8601String(),
          branch.revenueMinor,
          null,
          branch.transactionCount,
        ],
    ];
    return rows.map(_csvRow).join('\r\n');
  }
}

String _csvRow(List<Object?> values) =>
    values.map((value) => _escapeCsv(value)).join(',');

String _escapeCsv(Object? value) {
  final text = value?.toString() ?? '';
  if (!text.contains(',') && !text.contains('"') && !text.contains('\n')) {
    return text;
  }
  return '"${text.replaceAll('"', '""')}"';
}

class _DailyAcc {
  int revenue = 0;
  int count = 0;
}

class _ProductAcc {
  _ProductAcc({
    required this.variantId,
    required this.displayName,
    required this.sku,
  });
  final String variantId;
  final String displayName;
  final String sku;
  int qty = 0;
  int revenue = 0;
  int profit = 0;

  TopProduct toEntity() => TopProduct(
        variantId: variantId,
        displayName: displayName,
        sku: sku,
        quantitySold: qty,
        revenueMinor: revenue,
        grossProfitMinor: profit,
      );
}
