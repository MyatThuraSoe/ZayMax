import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/core_providers.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../data/report_csv_exporter.dart';
import '../../data/report_repository_impl.dart';
import '../../domain/entities/report_entities.dart';
import '../../domain/repositories/report_repository.dart';

final reportRepositoryProvider = Provider<ReportRepository>((ref) {
  return ReportRepositoryImpl(ref.watch(appDatabaseProvider));
});

final reportCsvExporterProvider = Provider<ReportCsvExporter>((ref) {
  return ReportCsvExporter(ref.watch(reportRepositoryProvider));
});

class ReportPeriod extends Notifier<DateTimeRangeValue> {
  @override
  DateTimeRangeValue build() {
    final now = DateTime.now();
    return DateTimeRangeValue(
      from: DateTime(now.year, now.month, 1),
      to: DateTime(now.year, now.month + 1, 1),
    );
  }

  void set(DateTime from, DateTime toExclusive) {
    state = DateTimeRangeValue(from: from, to: toExclusive);
  }
}

class DateTimeRangeValue {
  const DateTimeRangeValue({required this.from, required this.to});
  final DateTime from;
  final DateTime to;
}

final reportPeriodProvider = NotifierProvider<ReportPeriod, DateTimeRangeValue>(
  ReportPeriod.new,
);

final reportFilterProvider = Provider<ReportFilter?>((ref) {
  final session = ref.watch(sessionControllerProvider);
  final org = session.business?.id;
  if (org == null) return null;
  final period = ref.watch(reportPeriodProvider);
  return ReportFilter(
    organizationId: org,
    branchId: session.branch?.id,
    from: period.from,
    to: period.to,
  );
});

final revenueReportProvider = FutureProvider<RevenueSummary?>((ref) {
  final filter = ref.watch(reportFilterProvider);
  return filter == null
      ? Future.value()
      : ref.watch(reportRepositoryProvider).revenueSummary(filter);
});

final profitReportProvider = FutureProvider<ProfitSummary?>((ref) {
  final filter = ref.watch(reportFilterProvider);
  return filter == null
      ? Future.value()
      : ref.watch(reportRepositoryProvider).profitSummary(filter);
});

final salesTrendProvider = FutureProvider<List<DailySalesPoint>>((ref) {
  final filter = ref.watch(reportFilterProvider);
  return filter == null
      ? Future.value(const [])
      : ref.watch(reportRepositoryProvider).dailySalesTrend(filter);
});

final topProductsProvider = FutureProvider<List<TopProduct>>((ref) {
  final filter = ref.watch(reportFilterProvider);
  return filter == null
      ? Future.value(const [])
      : ref.watch(reportRepositoryProvider).topProducts(filter);
});

final expenseCategoryReportProvider =
    FutureProvider<List<ExpenseSummaryByCategory>>((ref) {
  final filter = ref.watch(reportFilterProvider);
  return filter == null
      ? Future.value(const [])
      : ref.watch(reportRepositoryProvider).expensesByCategory(filter);
});

final cashFlowReportProvider = FutureProvider<CashFlowSummary?>((ref) {
  final filter = ref.watch(reportFilterProvider);
  return filter == null
      ? Future.value()
      : ref.watch(reportRepositoryProvider).cashFlow(filter);
});

final inventoryValuationProvider =
    FutureProvider<List<InventoryValuationItem>>((ref) {
  final session = ref.watch(sessionControllerProvider);
  final org = session.business?.id;
  final branch = session.branch?.id;
  return org == null || branch == null
      ? Future.value(const [])
      : ref.watch(reportRepositoryProvider).inventoryValuation(
            organizationId: org,
            branchId: branch,
          );
});

final branchPerformanceProvider =
    FutureProvider<List<BranchPerformance>>((ref) {
  final filter = ref.watch(reportFilterProvider);
  if (filter == null) return Future.value(const []);
  return ref.watch(reportRepositoryProvider).branchPerformance(
        ReportFilter(
          organizationId: filter.organizationId,
          from: filter.from,
          to: filter.to,
        ),
      );
});
