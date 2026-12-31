import '../entities/report_entities.dart';

abstract interface class ReportRepository {
  Future<RevenueSummary> revenueSummary(ReportFilter filter);
  Future<ProfitSummary> profitSummary(ReportFilter filter);
  Future<List<DailySalesPoint>> dailySalesTrend(ReportFilter filter);
  Future<List<TopProduct>> topProducts(ReportFilter filter, {int limit = 10});
  Future<List<ExpenseSummaryByCategory>> expensesByCategory(
    ReportFilter filter,
  );
  Future<CashFlowSummary> cashFlow(ReportFilter filter);
  Future<List<InventoryValuationItem>> inventoryValuation({
    required String organizationId,
    required String branchId,
  });
  Future<List<BranchPerformance>> branchPerformance(ReportFilter filter);
  Future<String> exportCsv(
    ReportFilter filter, {
    bool includeProfit = true,
    bool includeInventoryValuation = true,
  });
}
