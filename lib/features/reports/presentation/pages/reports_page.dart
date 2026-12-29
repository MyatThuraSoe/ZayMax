import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../domain/entities/report_entities.dart';
import '../providers/report_providers.dart';

class ReportsPage extends ConsumerWidget {
  const ReportsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final revenue = ref.watch(revenueReportProvider);
    final profit = ref.watch(profitReportProvider);
    final trend = ref.watch(salesTrendProvider);
    final products = ref.watch(topProductsProvider);
    final expenses = ref.watch(expenseCategoryReportProvider);
    final cashFlow = ref.watch(cashFlowReportProvider);
    final valuation = ref.watch(inventoryValuationProvider);
    final branches = ref.watch(branchPerformanceProvider);
    final period = ref.watch(reportPeriodProvider);
    final filter = ref.watch(reportFilterProvider);

    return ListView(
      children: [
        PageHeader(
          title: 'Reports & accounting',
          subtitle:
              'Revenue, profit, cash flow and inventory value from real transactions.',
          action: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              OutlinedButton.icon(
                onPressed: filter == null
                    ? null
                    : () => _exportCsv(context, ref, filter),
                icon: const Icon(Icons.download),
                label: const Text('Export CSV'),
              ),
              const SizedBox(width: AppSpacing.sm),
              OutlinedButton.icon(
                onPressed: () => _pickRange(context, ref, period),
                icon: const Icon(Icons.date_range),
                label: Text(
                  '${_date(period.from)} to '
                  '${_date(period.to.subtract(const Duration(days: 1)))}',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        revenue.when(
          loading: () => const ZxLoading(),
          error: (e, _) => _error(e),
          data: (r) => r == null
              ? const SizedBox.shrink()
              : Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _Metric('Net revenue', Money(r.netRevenueMinor).format()),
                    _Metric('Transactions', '${r.transactionCount}'),
                    _Metric('Returns', Money(r.returnedMinor).format()),
                  ],
                ),
        ),
        const SizedBox(height: AppSpacing.lg),
        profit.when(
          loading: () => const SizedBox.shrink(),
          error: (e, _) => _error(e),
          data: (p) => p == null
              ? const SizedBox.shrink()
              : Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _Metric('COGS', Money(p.cogsMinor).format()),
                    _Metric('Gross profit', Money(p.grossProfitMinor).format()),
                    _Metric('Expenses', Money(p.expensesMinor).format()),
                    _Metric('Net profit', Money(p.netProfitMinor).format()),
                  ],
                ),
        ),
        const SizedBox(height: AppSpacing.xl),
        _Section(
          title: 'Daily sales',
          child: trend.when(
            loading: () => const ZxLoading(),
            error: (e, _) => _error(e),
            data: (rows) => rows.isEmpty
                ? const Text('No sales in this period.')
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
                title: 'Top products',
                child: products.when(
                  loading: () => const ZxLoading(),
                  error: (e, _) => _error(e),
                  data: (rows) => Column(
                    children: [
                      for (final row in rows)
                        ListTile(
                          dense: true,
                          title: Text(row.displayName),
                          subtitle:
                              Text('${row.quantitySold} sold · ${row.sku}'),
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
                title: 'Expenses by category',
                child: expenses.when(
                  loading: () => const ZxLoading(),
                  error: (e, _) => _error(e),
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
          title: 'Cash flow',
          child: cashFlow.when(
            loading: () => const ZxLoading(),
            error: (e, _) => _error(e),
            data: (row) => row == null
                ? const SizedBox.shrink()
                : Wrap(
                    spacing: 24,
                    children: [
                      Text('Inflows: ${Money(row.inflowMinor).format()}'),
                      Text('Outflows: ${Money(row.outflowMinor).format()}'),
                      Text('Net: ${Money(row.netMinor).format()}'),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        _Section(
          title:
              'Inventory valuation · ${ref.watch(sessionControllerProvider).branch?.name ?? ''}',
          child: valuation.when(
            loading: () => const ZxLoading(),
            error: (e, _) => _error(e),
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
          title: 'Branch performance',
          child: branches.when(
            loading: () => const ZxLoading(),
            error: (e, _) => _error(e),
            data: (rows) => Column(
              children: [
                for (final row in rows)
                  ListTile(
                    title: Text(row.branchName),
                    subtitle: Text(
                      '${row.transactionCount} transactions · expenses ${Money(row.expensesMinor).format()}',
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

  static Widget _error(Object error) => Text('Could not load report: $error');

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
    ReportFilter filter,
  ) async {
    try {
      final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-');
      final location = await getSaveLocation(
        acceptedTypeGroups: const [
          XTypeGroup(label: 'CSV spreadsheet', extensions: ['csv']),
        ],
        suggestedName: 'zaymax-report-$timestamp.csv',
      );
      if (location == null || !context.mounted) return;
      final filePath = await ref
          .read(reportCsvExporterProvider)
          .export(filter, outputPath: location.path);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Report exported to $filePath')),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not export report: $error')),
      );
    }
  }

  static String _date(DateTime value) =>
      '${value.year}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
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
