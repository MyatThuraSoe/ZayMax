import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../domain/entities/report_entities.dart';
import '../providers/report_providers.dart';

class ReportsPage extends ConsumerWidget {
  const ReportsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final session = ref.watch(sessionControllerProvider);
    final canViewProfit = session.can(ZxPermission.viewProfitReports.code);
    final canViewCostPrices = session.can(ZxPermission.viewCostPrices.code);
    final revenue = ref.watch(revenueReportProvider);
    final profit = canViewProfit ? ref.watch(profitReportProvider) : null;
    final trend = ref.watch(salesTrendProvider);
    final products = ref.watch(topProductsProvider);
    final expenses = ref.watch(expenseCategoryReportProvider);
    final cashFlow = ref.watch(cashFlowReportProvider);
    final valuation =
        canViewCostPrices ? ref.watch(inventoryValuationProvider) : null;
    final branches = ref.watch(branchPerformanceProvider);
    final period = ref.watch(reportPeriodProvider);
    final filter = ref.watch(reportFilterProvider);

    return ListView(
      children: [
        PageHeader(
          title: l10n.reportsTitle,
          subtitle: l10n.reportsSubtitle,
          action: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              OutlinedButton.icon(
                onPressed: filter == null
                    ? null
                    : () => _exportCsv(
                          context,
                          ref,
                          filter,
                          includeProfit: canViewProfit,
                          includeInventoryValuation: canViewCostPrices,
                        ),
                icon: const Icon(Icons.download),
                label: Text(l10n.exportCsv),
              ),
              const SizedBox(width: AppSpacing.sm),
              OutlinedButton.icon(
                onPressed: () => _pickRange(context, ref, period),
                icon: const Icon(Icons.date_range),
                label: Text(
                  l10n.reportDateRange(
                    _date(period.from),
                    _date(period.to.subtract(const Duration(days: 1))),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        revenue.when(
          loading: () => const ZxLoading(),
          error: (e, _) => _error(l10n, e),
          data: (r) => r == null
              ? const SizedBox.shrink()
              : Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _Metric(l10n.netRevenue, Money(r.netRevenueMinor).format()),
                    _Metric(l10n.transactions, '${r.transactionCount}'),
                    _Metric(l10n.returns, Money(r.returnedMinor).format()),
                  ],
                ),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (profit != null)
          profit.when(
            loading: () => const SizedBox.shrink(),
            error: (e, _) => _error(l10n, e),
            data: (p) => p == null
                ? const SizedBox.shrink()
                : Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      _Metric(l10n.cogsAbbrev, Money(p.cogsMinor).format()),
                      _Metric(
                        l10n.grossProfit,
                        Money(p.grossProfitMinor).format(),
                      ),
                      _Metric(
                        l10n.navExpenses,
                        Money(p.expensesMinor).format(),
                      ),
                      _Metric(l10n.netProfit, Money(p.netProfitMinor).format()),
                    ],
                  ),
          )
        else
          _AccessNotice(message: l10n.profitReportsAccessDenied),
        const SizedBox(height: AppSpacing.xl),
        _Section(
          title: l10n.dailySales,
          child: trend.when(
            loading: () => const ZxLoading(),
            error: (e, _) => _error(l10n, e),
            data: (rows) => rows.isEmpty
                ? Text(l10n.noSalesInPeriod)
                : Column(
                    children: [
                      for (final row in rows)
                        ListTile(
                          dense: true,
                          title: Text(_date(row.date)),
                          subtitle:
                              Text('${row.transactionCount} transactions'),
                          trailing: Text(Money(row.revenueMinor).format()),
                        ),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _Section(
                title: l10n.topProducts,
                child: products.when(
                  loading: () => const ZxLoading(),
                  error: (e, _) => _error(l10n, e),
                  data: (rows) => Column(
                    children: [
                      for (final row in rows)
                        ListTile(
                          dense: true,
                          title: Text(row.displayName),
                          subtitle: Text(
                            l10n.topProductNetUnits(
                              '${row.quantitySold}',
                              row.sku,
                            ),
                          ),
                          trailing: Text(Money(row.revenueMinor).format()),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: _Section(
                title: l10n.expensesByCategory,
                child: expenses.when(
                  loading: () => const ZxLoading(),
                  error: (e, _) => _error(l10n, e),
                  data: (rows) => Column(
                    children: [
                      for (final row in rows)
                        ListTile(
                          dense: true,
                          title: Text(row.categoryName),
                          trailing: Text(Money(row.totalMinor).format()),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        _Section(
          title: l10n.cashFlow,
          child: cashFlow.when(
            loading: () => const ZxLoading(),
            error: (e, _) => _error(l10n, e),
            data: (row) => row == null
                ? const SizedBox.shrink()
                : Wrap(
                    spacing: 24,
                    children: [
                      Text(
                        '${l10n.inflows}: ${Money(row.inflowMinor).format()}',
                      ),
                      Text(
                        '${l10n.outflows}: ${Money(row.outflowMinor).format()}',
                      ),
                      Text('${l10n.net}: ${Money(row.netMinor).format()}'),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        _Section(
          title: l10n.inventoryValuation(
            ref.watch(sessionControllerProvider).branch?.name ?? '',
          ),
          child: valuation == null
              ? _AccessNotice(message: l10n.costPricesAccessDenied)
              : valuation.when(
                  loading: () => const ZxLoading(),
                  error: (e, _) => _error(l10n, e),
                  data: (rows) => Column(
                    children: [
                      for (final row in rows.take(20))
                        ListTile(
                          dense: true,
                          title: Text(row.displayName),
                          subtitle: Text(
                            '${row.quantityOnHand} × ${Money(row.unitCostMinor).format()}',
                          ),
                          trailing: Text(Money(row.totalValueMinor).format()),
                        ),
                    ],
                  ),
                ),
        ),
        const SizedBox(height: AppSpacing.lg),
        _Section(
          title: l10n.branchPerformance,
          child: branches.when(
            loading: () => const ZxLoading(),
            error: (e, _) => _error(l10n, e),
            data: (rows) => Column(
              children: [
                for (final row in rows)
                  ListTile(
                    title: Text(row.branchName),
                    subtitle: Text(
                      l10n.transactionsAndExpenses(
                        '${row.transactionCount}',
                        Money(row.expensesMinor).format(),
                      ),
                    ),
                    trailing: Text(Money(row.revenueMinor).format()),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 40),
      ],
    );
  }

  static Widget _error(AppLocalizations l10n, Object error) =>
      Text(l10n.reportLoadError('$error'));

  Future<void> _pickRange(
    BuildContext context,
    WidgetRef ref,
    DateTimeRangeValue current,
  ) async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      initialDateRange: DateTimeRange(
        start: current.from,
        end: current.to.subtract(const Duration(days: 1)),
      ),
    );
    if (range != null) {
      ref.read(reportPeriodProvider.notifier).set(
            DateTime(range.start.year, range.start.month, range.start.day),
            DateTime(range.end.year, range.end.month, range.end.day + 1),
          );
    }
  }

  Future<void> _exportCsv(
    BuildContext context,
    WidgetRef ref,
    ReportFilter filter, {
    required bool includeProfit,
    required bool includeInventoryValuation,
  }) async {
    try {
      final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-');
      final location = await getSaveLocation(
        acceptedTypeGroups: const [
          XTypeGroup(label: 'CSV spreadsheet', extensions: ['csv']),
        ],
        suggestedName: 'zaymax-report-$timestamp.csv',
      );
      if (location == null || !context.mounted) return;
      final filePath = await ref.read(reportCsvExporterProvider).export(
            filter,
            outputPath: location.path,
            includeProfit: includeProfit,
            includeInventoryValuation: includeInventoryValuation,
          );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.reportExported(filePath)),
        ),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content:
              Text(AppLocalizations.of(context)!.reportExportError('$error')),
        ),
      );
    }
  }

  static String _date(DateTime value) =>
      '${value.year}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
}

class _AccessNotice extends StatelessWidget {
  const _AccessNotice({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.lock_outline,
            color: Theme.of(context).colorScheme.error,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: Text(message)),
        ],
      );
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 210,
        child: ZxCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 8),
              Text(value, style: Theme.of(context).textTheme.headlineSmall),
            ],
          ),
        ),
      );
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => ZxCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            child,
          ],
        ),
      );
}
