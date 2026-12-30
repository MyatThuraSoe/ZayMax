import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../domain/entities/report_entities.dart';
import '../domain/repositories/report_repository.dart';

class ReportRepositoryImpl implements ReportRepository {
  ReportRepositoryImpl(this._db);
  final AppDatabase _db;

  @override
  Future<RevenueSummary> revenueSummary(ReportFilter filter) async {
    final salesTotalExpr = (_db.sales.totalMinor - _db.sales.taxMinor).sum();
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

    final returnsTotalExpr =
        (_db.saleReturns.refundMinor - _db.saleReturns.taxRefundMinor).sum();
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
    final branchPredicate =
        filter.branchId == null ? '' : ' AND s.branch_id = ?';
    final saleVariables = [
      Variable.withString(filter.organizationId),
      Variable.withDateTime(filter.from),
      Variable.withDateTime(filter.to),
      if (filter.branchId != null) Variable.withString(filter.branchId!),
    ];
    final cogsRow = await _db.customSelect(
      '''
SELECT COALESCE(SUM(si.unit_cost_minor * si.quantity), 0) AS cogs_minor
FROM sale_items si
JOIN sales s ON s.id = si.sale_id
WHERE s.organization_id = ?
  AND s.status IN ('completed', 'partially_returned', 'returned')
  AND s.completed_at >= ? AND s.completed_at < ?$branchPredicate
''',
      variables: saleVariables,
    ).getSingle();
    final salesCogsMinor = cogsRow.read<int>('cogs_minor');

    final returnBranchPredicate =
        filter.branchId == null ? '' : ' AND r.branch_id = ?';
    final returnVariables = [
      Variable.withString(filter.organizationId),
      Variable.withDateTime(filter.from),
      Variable.withDateTime(filter.to),
      if (filter.branchId != null) Variable.withString(filter.branchId!),
    ];
    final returnedCogsRow = await _db.customSelect(
      '''
SELECT COALESCE(SUM(si.unit_cost_minor * ri.quantity), 0) AS returned_cogs_minor
FROM sale_return_items ri
JOIN sale_returns r ON r.id = ri.sale_return_id
JOIN sale_items si ON si.id = ri.sale_item_id
WHERE r.organization_id = ? AND ri.restockable = 1
  AND r.completed_at >= ? AND r.completed_at < ?$returnBranchPredicate
''',
      variables: returnVariables,
    ).getSingle();
    final cogsMinor =
        salesCogsMinor - returnedCogsRow.read<int>('returned_cogs_minor');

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
    final salesBranchPredicate =
        filter.branchId == null ? '' : ' AND branch_id = ?';
    final returnBranchPredicate =
        filter.branchId == null ? '' : ' AND branch_id = ?';
    final salesVariables = [
      Variable.withString(filter.organizationId),
      Variable.withDateTime(filter.from),
      Variable.withDateTime(filter.to),
      if (filter.branchId != null) Variable.withString(filter.branchId!),
    ];
    final returnVariables = [
      Variable.withString(filter.organizationId),
      Variable.withDateTime(filter.from),
      Variable.withDateTime(filter.to),
      if (filter.branchId != null) Variable.withString(filter.branchId!),
    ];
    final rows = await _db.customSelect(
      '''
SELECT event_day AS sale_day,
       SUM(revenue_minor) AS revenue_minor,
       SUM(transaction_count) AS transaction_count
FROM (
  SELECT date(completed_at) AS event_day,
         SUM(total_minor - tax_minor) AS revenue_minor,
         COUNT(*) AS transaction_count
  FROM sales
  WHERE organization_id = ?
    AND status IN ('completed', 'partially_returned', 'returned')
    AND completed_at >= ? AND completed_at < ?$salesBranchPredicate
  GROUP BY date(completed_at)
  UNION ALL
  SELECT date(completed_at) AS event_day,
         -SUM(refund_minor - tax_refund_minor) AS revenue_minor,
         0 AS transaction_count
  FROM sale_returns
  WHERE organization_id = ?
    AND completed_at >= ? AND completed_at < ?$returnBranchPredicate
  GROUP BY date(completed_at)
)
GROUP BY event_day
ORDER BY event_day
''',
      variables: [...salesVariables, ...returnVariables],
    ).get();

    return rows
        .map(
          (row) => DailySalesPoint(
            date: DateTime.parse(row.read<String>('sale_day')),
            revenueMinor: row.read<int>('revenue_minor'),
            transactionCount: row.read<int>('transaction_count'),
          ),
        )
        .toList();
  }

  @override
  Future<List<TopProduct>> topProducts(
    ReportFilter filter, {
    int limit = 10,
  }) async {
    if (limit <= 0) {
      throw ArgumentError.value(limit, 'limit', 'Must be positive.');
    }

    final salesBranchPredicate =
        filter.branchId == null ? '' : ' AND s.branch_id = ?';
    final returnBranchPredicate =
        filter.branchId == null ? '' : ' AND r.branch_id = ?';
    final salesVariables = [
      Variable.withString(filter.organizationId),
      Variable.withDateTime(filter.from),
      Variable.withDateTime(filter.to),
      if (filter.branchId != null) Variable.withString(filter.branchId!),
    ];
    final returnVariables = [
      Variable.withString(filter.organizationId),
      Variable.withDateTime(filter.from),
      Variable.withDateTime(filter.to),
      if (filter.branchId != null) Variable.withString(filter.branchId!),
    ];
    final rows = await _db.customSelect(
      '''
WITH filtered_sales AS (
  SELECT si.*, s.completed_at
  FROM sale_items si
  JOIN sales s ON s.id = si.sale_id
  WHERE s.organization_id = ?
    AND s.status IN ('completed', 'partially_returned', 'returned')
    AND s.completed_at >= ? AND s.completed_at < ?$salesBranchPredicate
), ranked_sales AS (
  SELECT *, ROW_NUMBER() OVER (
    PARTITION BY product_variant_id ORDER BY completed_at, id
  ) AS display_rank
  FROM filtered_sales
), sales_aggregates AS (
  SELECT product_variant_id,
         SUM(quantity) AS quantity_sold,
         SUM(line_total_minor - line_discount_minor) AS revenue_minor,
         SUM(line_total_minor - line_discount_minor -
             unit_cost_minor * quantity) AS gross_profit_minor
  FROM filtered_sales
  GROUP BY product_variant_id
), filtered_returns AS (
  SELECT si.product_variant_id, si.product_name, si.variant_name, si.sku,
         si.unit_cost_minor, ri.quantity, ri.refund_minor,
         r.refund_minor AS return_total_minor,
         r.tax_refund_minor, ri.restockable
  FROM sale_return_items ri
  JOIN sale_returns r ON r.id = ri.sale_return_id
  JOIN sale_items si ON si.id = ri.sale_item_id
  WHERE r.organization_id = ?
    AND r.completed_at >= ? AND r.completed_at < ?$returnBranchPredicate
), return_aggregates AS (
  SELECT product_variant_id,
         product_name,
         variant_name,
         sku,
         SUM(quantity) AS quantity_returned,
         SUM(refund_minor - CASE
           WHEN return_total_minor = 0 THEN 0
           ELSE CAST((refund_minor * tax_refund_minor +
                      return_total_minor / 2) / return_total_minor AS INTEGER)
         END) AS returned_revenue_minor,
         SUM(CASE WHEN restockable = 1
                  THEN unit_cost_minor * quantity ELSE 0 END)
           AS returned_cogs_minor
  FROM filtered_returns
  GROUP BY product_variant_id
), variants AS (
  SELECT product_variant_id FROM sales_aggregates
  UNION
  SELECT product_variant_id FROM return_aggregates
)
SELECT variants.product_variant_id AS variant_id,
       COALESCE(ranked_sales.product_name, return_aggregates.product_name)
         AS product_name,
       COALESCE(ranked_sales.variant_name, return_aggregates.variant_name)
         AS variant_name,
       COALESCE(ranked_sales.sku, return_aggregates.sku) AS sku,
       COALESCE(sales_aggregates.quantity_sold, 0) -
         COALESCE(return_aggregates.quantity_returned, 0) AS quantity_sold,
       COALESCE(sales_aggregates.revenue_minor, 0) -
         COALESCE(return_aggregates.returned_revenue_minor, 0) AS revenue_minor,
       COALESCE(sales_aggregates.gross_profit_minor, 0) -
         COALESCE(return_aggregates.returned_revenue_minor, 0) +
         COALESCE(return_aggregates.returned_cogs_minor, 0)
         AS gross_profit_minor
FROM variants
LEFT JOIN sales_aggregates
  ON sales_aggregates.product_variant_id = variants.product_variant_id
LEFT JOIN ranked_sales
  ON ranked_sales.product_variant_id = variants.product_variant_id
 AND ranked_sales.display_rank = 1
LEFT JOIN return_aggregates
  ON return_aggregates.product_variant_id = variants.product_variant_id
ORDER BY revenue_minor DESC
LIMIT ?
''',
      variables: [
        ...salesVariables,
        ...returnVariables,
        Variable.withInt(limit),
      ],
    ).get();

    return rows.map((row) {
      final productName = row.read<String>('product_name');
      final variantName = row.readNullable<String>('variant_name');
      return TopProduct(
        variantId: row.read<String>('variant_id'),
        displayName: variantName != null && variantName.isNotEmpty
            ? '$productName · $variantName'
            : productName,
        sku: row.read<String>('sku'),
        quantitySold: row.read<int>('quantity_sold'),
        revenueMinor: row.read<int>('revenue_minor'),
        grossProfitMinor: row.read<int>('gross_profit_minor'),
      );
    }).toList();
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
  Future<String> exportCsv(
    ReportFilter filter, {
    bool includeProfit = true,
    bool includeInventoryValuation = true,
  }) async {
    final revenue = await revenueSummary(filter);
    final profit = includeProfit ? await profitSummary(filter) : null;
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
    final valuation = !includeInventoryValuation || filter.branchId == null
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
      if (profit != null) ...[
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
      if (includeInventoryValuation)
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
