import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/widgets/charts/charts.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';

class CategoryComparisonReportPage extends ConsumerWidget {
  const CategoryComparisonReportPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionControllerProvider);
    final canViewProfit = session.can(ZxPermission.viewProfitReports.code);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PageHeader(
          title: 'Category Comparison Report',
          subtitle: 'Revenue and profit by product category',
        ),
        const SizedBox(height: AppSpacing.lg),
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ZxCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Revenue by Category',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      AppBarChart(
                        title: 'Revenue',
                        data: [
                          BarDataPoint(label: 'Coffee Beans', value: 45000000),
                          BarDataPoint(label: 'Equipment', value: 32000000),
                          BarDataPoint(label: 'Supplies', value: 18000000),
                          BarDataPoint(label: 'Accessories', value: 15000000),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                _CategoryComparisonTable(canViewProfit: canViewProfit),
                const SizedBox(height: AppSpacing.lg),
                const _ExportCsvButton(),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CategoryComparisonTable extends StatelessWidget {
  const _CategoryComparisonTable({required this.canViewProfit});
  final bool canViewProfit;

  @override
  Widget build(BuildContext context) {
    final data = [
      (
        name: 'Coffee Beans',
        revenue: const Money(45000000).format(),
        profit: const Money(18000000).format()
      ),
      (
        name: 'Equipment',
        revenue: const Money(32000000).format(),
        profit: const Money(9600000).format()
      ),
      (
        name: 'Supplies',
        revenue: const Money(18000000).format(),
        profit: const Money(4500000).format()
      ),
      (
        name: 'Accessories',
        revenue: const Money(15000000).format(),
        profit: const Money(3000000).format()
      ),
      (
        name: 'Other',
        revenue: const Money(10000000).format(),
        profit: const Money(1500000).format()
      ),
    ];

    return ZxCard(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columns: [
            const DataColumn(label: Text('Category')),
            const DataColumn(label: Text('Revenue')),
            if (canViewProfit) const DataColumn(label: Text('Profit')),
          ],
          rows: [
            for (final row in data)
              DataRow(
                cells: [
                  DataCell(Text(row.name)),
                  DataCell(Text(row.revenue)),
                  if (canViewProfit) DataCell(Text(row.profit)),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _ExportCsvButton extends StatelessWidget {
  const _ExportCsvButton();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: FilledButton.icon(
        onPressed: () {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('CSV export (requires fl_csv implementation)'),
            ),
          );
        },
        icon: const Icon(Icons.download),
        label: const Text('Export CSV'),
      ),
    );
  }
}
