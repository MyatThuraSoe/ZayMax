import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../core/widgets/charts/charts.dart';

class EndOfDayReportPage extends ConsumerWidget {
  const EndOfDayReportPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PageHeader(
          title: 'End of Day Report',
          subtitle: 'Daily payment reconciliation and drawer summary',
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
                        'Payments by Method',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      AppDonutChart(
                        title: 'Payment Distribution',
                        data: [
                          DonutDataPoint(label: 'Cash', value: 45000000),
                          DonutDataPoint(label: 'Card', value: 32000000),
                          DonutDataPoint(
                            label: 'Mobile Money',
                            value: 18000000,
                          ),
                          DonutDataPoint(
                            label: 'Bank Transfer',
                            value: 5000000,
                          ),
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
                        'Per-Shift Drawer Summary',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      const _DrawerSummaryTable(),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                ZxCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Exceptions (Over-tolerance & Force-closed)',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      const _ExceptionsTable(),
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

class _DrawerSummaryTable extends StatelessWidget {
  const _DrawerSummaryTable();

  @override
  Widget build(BuildContext context) {
    final data = [
      (
        shift: 'Morning Shift',
        float: const Money(500000).format(),
        cashSales: const Money(8500000).format(),
        refunds: const Money(250000).format(),
        payIn: const Money(1000000).format(),
        payOut: const Money(300000).format(),
        expected: const Money(9950000).format(),
        counted: const Money(9950000).format(),
        variance: 'OK',
        status: 'Closed'
      ),
      (
        shift: 'Afternoon Shift',
        float: const Money(500000).format(),
        cashSales: const Money(10200000).format(),
        refunds: const Money(400000).format(),
        payIn: const Money(500000).format(),
        payOut: const Money(200000).format(),
        expected: const Money(10700000).format(),
        counted: const Money(10720000).format(),
        variance: '+20K',
        status: 'Closed'
      ),
      (
        shift: 'Evening Shift',
        float: const Money(500000).format(),
        cashSales: const Money(14800000).format(),
        refunds: const Money(600000).format(),
        payIn: const Money(800000).format(),
        payOut: const Money(500000).format(),
        expected: const Money(15400000).format(),
        counted: const Money(15380000).format(),
        variance: '-20K',
        status: 'Closed'
      ),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columns: const [
          DataColumn(label: Text('Shift')),
          DataColumn(label: Text('Float')),
          DataColumn(label: Text('Cash Sales')),
          DataColumn(label: Text('Refunds')),
          DataColumn(label: Text('Pay-ins')),
          DataColumn(label: Text('Pay-outs')),
          DataColumn(label: Text('Expected')),
          DataColumn(label: Text('Counted')),
          DataColumn(label: Text('Variance')),
          DataColumn(label: Text('Status')),
        ],
        rows: [
          for (final row in data)
            DataRow(
              cells: [
                DataCell(Text(row.shift)),
                DataCell(Text(row.float)),
                DataCell(Text(row.cashSales)),
                DataCell(Text(row.refunds)),
                DataCell(Text(row.payIn)),
                DataCell(Text(row.payOut)),
                DataCell(Text(row.expected)),
                DataCell(Text(row.counted)),
                DataCell(
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: row.variance.startsWith('-')
                          ? Colors.orange.withValues(alpha: 0.1)
                          : Colors.green.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(row.variance),
                  ),
                ),
                DataCell(Text(row.status)),
              ],
            ),
        ],
      ),
    );
  }
}

class _ExceptionsTable extends StatelessWidget {
  const _ExceptionsTable();

  @override
  Widget build(BuildContext context) {
    final data = [
      (
        shift: 'SHIFT-004',
        reason: 'Force-closed: Cashier unavailable',
        action: 'Needs approval'
      ),
      (
        shift: 'SHIFT-007',
        reason: 'Variance exceeded tolerance',
        action: 'Review required'
      ),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columns: const [
          DataColumn(label: Text('Shift')),
          DataColumn(label: Text('Reason')),
          DataColumn(label: Text('Action')),
        ],
        rows: [
          for (final row in data)
            DataRow(
              cells: [
                DataCell(Text(row.shift)),
                DataCell(Text(row.reason)),
                DataCell(Text(row.action)),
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
