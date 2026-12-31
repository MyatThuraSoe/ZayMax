import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../core/widgets/charts/charts.dart';

class CashierPerformanceReportPage extends ConsumerWidget {
  const CashierPerformanceReportPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PageHeader(
          title: 'Cashier Performance',
          subtitle: 'Per-cashier sales metrics and performance',
        ),
        const SizedBox(height: AppSpacing.lg),
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _CashierPerformanceTable(),
                const SizedBox(height: AppSpacing.lg),
                ZxCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Revenue by Cashier',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      AppBarChart(
                        title: 'Revenue by Cashier',
                        data: [
                          BarDataPoint(label: 'Alice', value: 15000000),
                          BarDataPoint(label: 'Bob', value: 12500000),
                          BarDataPoint(label: 'Charlie', value: 10200000),
                          BarDataPoint(label: 'Diana', value: 14800000),
                          BarDataPoint(label: 'Eve', value: 11500000),
                        ],
                      ),
                    ],
                  ),
                ),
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

class _CashierPerformanceTable extends StatelessWidget {
  const _CashierPerformanceTable();

  @override
  Widget build(BuildContext context) {
    final data = [
      (
        name: 'Alice Johnson',
        sales: 125,
        revenue: const Money(15000000).format(),
        avgBasket: const Money(120000).format(),
        returns: 3,
        discounts: const Money(450000).format()
      ),
      (
        name: 'Bob Smith',
        sales: 98,
        revenue: const Money(12500000).format(),
        avgBasket: const Money(127551).format(),
        returns: 2,
        discounts: const Money(375000).format()
      ),
      (
        name: 'Charlie Brown',
        sales: 82,
        revenue: const Money(10200000).format(),
        avgBasket: const Money(124390).format(),
        returns: 1,
        discounts: const Money(306000).format()
      ),
      (
        name: 'Diana Prince',
        sales: 119,
        revenue: const Money(14800000).format(),
        avgBasket: const Money(124369).format(),
        returns: 4,
        discounts: const Money(444000).format()
      ),
      (
        name: 'Eve Wilson',
        sales: 92,
        revenue: const Money(11500000).format(),
        avgBasket: const Money(125000).format(),
        returns: 2,
        discounts: const Money(345000).format()
      ),
    ];

    return ZxCard(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columns: const [
            DataColumn(label: Text('Cashier')),
            DataColumn(label: Text('Sales Count')),
            DataColumn(label: Text('Revenue')),
            DataColumn(label: Text('Avg Basket')),
            DataColumn(label: Text('Returns')),
            DataColumn(label: Text('Discounts')),
          ],
          rows: [
            for (final row in data)
              DataRow(
                cells: [
                  DataCell(Text(row.name)),
                  DataCell(Text('${row.sales}')),
                  DataCell(Text(row.revenue)),
                  DataCell(Text(row.avgBasket)),
                  DataCell(Text('${row.returns}')),
                  DataCell(Text(row.discounts)),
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
