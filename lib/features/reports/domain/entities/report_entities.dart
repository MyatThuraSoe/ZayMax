import 'package:flutter/foundation.dart';

/// Filter for all report queries.
@immutable
class ReportFilter {
  const ReportFilter({
    required this.organizationId,
    required this.from,
    required this.to,
    this.branchId,
  });
  final String organizationId;
  final DateTime from;
  final DateTime to;
  final String? branchId;
}

@immutable
class RevenueSummary {
  const RevenueSummary({
    required this.grossRevenueMinor,
    required this.returnedMinor,
    required this.netRevenueMinor,
    required this.transactionCount,
    required this.returnCount,
  });
  final int grossRevenueMinor;
  final int returnedMinor;
  final int netRevenueMinor;
  final int transactionCount;
  final int returnCount;
}

@immutable
class ProfitSummary {
  const ProfitSummary({
    required this.netRevenueMinor,
    required this.cogsMinor,
    required this.grossProfitMinor,
    required this.expensesMinor,
    required this.netProfitMinor,
  });
  final int netRevenueMinor;
  final int cogsMinor;
  final int grossProfitMinor;
  final int expensesMinor;
  final int netProfitMinor;

  double get grossMarginPct =>
      netRevenueMinor == 0 ? 0 : grossProfitMinor / netRevenueMinor * 100;
  double get netMarginPct =>
      netRevenueMinor == 0 ? 0 : netProfitMinor / netRevenueMinor * 100;
}

@immutable
class DailySalesPoint {
  const DailySalesPoint({
    required this.date,
    required this.revenueMinor,
    required this.transactionCount,
  });
  final DateTime date;
  final int revenueMinor;
  final int transactionCount;
}

@immutable
class TopProduct {
  const TopProduct({
    required this.variantId,
    required this.displayName,
    required this.sku,
    required this.quantitySold,
    required this.revenueMinor,
    required this.grossProfitMinor,
  });
  final String variantId;
  final String displayName;
  final String sku;
  final int quantitySold;
  final int revenueMinor;
  final int grossProfitMinor;
}

@immutable
class ExpenseSummaryByCategory {
  const ExpenseSummaryByCategory({
    required this.categoryName,
    required this.totalMinor,
  });
  final String categoryName;
  final int totalMinor;
}

@immutable
class CashFlowSummary {
  const CashFlowSummary({
    required this.inflowMinor,
    required this.outflowMinor,
    required this.netMinor,
  });
  final int inflowMinor;
  final int outflowMinor;
  final int netMinor;
}

@immutable
class InventoryValuationItem {
  const InventoryValuationItem({
    required this.variantId,
    required this.displayName,
    required this.sku,
    required this.quantityOnHand,
    required this.unitCostMinor,
    required this.totalValueMinor,
  });
  final String variantId;
  final String displayName;
  final String sku;
  final int quantityOnHand;
  final int unitCostMinor;
  final int totalValueMinor;
}

@immutable
class BranchPerformance {
  const BranchPerformance({
    required this.branchId,
    required this.branchName,
    required this.revenueMinor,
    required this.transactionCount,
    required this.expensesMinor,
  });
  final String branchId;
  final String branchName;
  final int revenueMinor;
  final int transactionCount;
  final int expensesMinor;
}
