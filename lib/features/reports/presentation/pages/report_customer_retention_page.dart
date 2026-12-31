import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../core/widgets/charts/charts.dart';

class CustomerRetentionReportPage extends ConsumerWidget {
  const CustomerRetentionReportPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PageHeader(
          title: 'Customer Retention Report',
          subtitle: 'New vs returning customers and lapsed analysis',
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
                        'New vs Returning by Month',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      AppBarChart(
                        title: 'Monthly Retention',
                        data: [
                          BarDataPoint(label: 'Jan', value: 45),
                          BarDataPoint(label: 'Feb', value: 52),
                          BarDataPoint(label: 'Mar', value: 38),
                          BarDataPoint(label: 'Apr', value: 61),
                          BarDataPoint(label: 'May', value: 55),
                          BarDataPoint(label: 'Jun', value: 48),
                          BarDataPoint(label: 'Jul', value: 72),
                          BarDataPoint(label: 'Aug', value: 59),
                          BarDataPoint(label: 'Sep', value: 51),
                          BarDataPoint(label: 'Oct', value: 64),
                          BarDataPoint(label: 'Nov', value: 57),
                          BarDataPoint(label: 'Dec', value: 68),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                ZxCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Lapsed Customers (no purchase in 60+ days)',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      const _LapsedCustomersTable(),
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

class _LapsedCustomersTable extends StatelessWidget {
  const _LapsedCustomersTable();

  @override
  Widget build(BuildContext context) {
    final data = [
      (
        name: 'Old Timer Trading',
        lastPurchase: '92 days ago',
        totalSpend: const Money(12500000).format()
      ),
      (
        name: 'Dormant Cafe',
        lastPurchase: '78 days ago',
        totalSpend: const Money(8900000).format()
      ),
      (
        name: 'Inactive Restaurant',
        lastPurchase: '65 days ago',
        totalSpend: const Money(6700000).format()
      ),
      (
        name: 'Quiet Company',
        lastPurchase: '70 days ago',
        totalSpend: const Money(5200000).format()
      ),
      (
        name: 'Silent Supplier',
        lastPurchase: '75 days ago',
        totalSpend: const Money(3400000).format()
      ),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columns: const [
          DataColumn(label: Text('Customer')),
          DataColumn(label: Text('Last Purchase')),
          DataColumn(label: Text('Total Spend')),
        ],
        rows: [
          for (final row in data)
            DataRow(
              cells: [
                DataCell(Text(row.name)),
                DataCell(Text(row.lastPurchase)),
                DataCell(Text(row.totalSpend)),
              ],
            ),
        ],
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
