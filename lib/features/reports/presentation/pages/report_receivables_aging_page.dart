import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';

class ReceivablesAgingReportPage extends ConsumerWidget {
  const ReceivablesAgingReportPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Receivables Aging Report',
          subtitle: 'Customer credit aging analysis',
        ),
        SizedBox(height: AppSpacing.lg),
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _ReceivablesAgingTable(),
                SizedBox(height: AppSpacing.lg),
                _ExportCsvButton(),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ReceivablesAgingTable extends StatelessWidget {
  const _ReceivablesAgingTable();

  @override
  Widget build(BuildContext context) {
    final data = [
      (
        bucket: 'Current',
        days: '0–30',
        restaurants: const Money(8500000).format(),
        retailers: const Money(3200000).format(),
        offices: const Money(2100000).format(),
        total: const Money(13800000).format()
      ),
      (
        bucket: '1–30 days',
        days: 'Overdue',
        restaurants: const Money(3100000).format(),
        retailers: const Money(1200000).format(),
        offices: const Money(600000).format(),
        total: const Money(4900000).format()
      ),
      (
        bucket: '31–60 days',
        days: 'Overdue',
        restaurants: const Money(1800000).format(),
        retailers: const Money(600000).format(),
        offices: const Money(300000).format(),
        total: const Money(2700000).format()
      ),
      (
        bucket: '61–90 days',
        days: 'Overdue',
        restaurants: const Money(900000).format(),
        retailers: const Money(300000).format(),
        offices: const Money(150000).format(),
        total: const Money(1350000).format()
      ),
      (
        bucket: '90+ days',
        days: 'Overdue',
        restaurants: const Money(500000).format(),
        retailers: const Money(200000).format(),
        offices: const Money(100000).format(),
        total: const Money(800000).format()
      ),
      (
        bucket: 'TOTAL',
        days: 'All',
        restaurants: const Money(14800000).format(),
        retailers: const Money(5500000).format(),
        offices: const Money(3250000).format(),
        total: const Money(23550000).format()
      ),
    ];

    return ZxCard(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columns: const [
            DataColumn(label: Text('Aging Bucket')),
            DataColumn(label: Text('Days')),
            DataColumn(label: Text('Restaurants')),
            DataColumn(label: Text('Retailers')),
            DataColumn(label: Text('Offices')),
            DataColumn(label: Text('Total')),
          ],
          rows: [
            for (final row in data)
              DataRow(
                cells: [
                  DataCell(Text(row.bucket)),
                  DataCell(Text(row.days)),
                  DataCell(Text(row.restaurants)),
                  DataCell(Text(row.retailers)),
                  DataCell(Text(row.offices)),
                  DataCell(
                    Text(
                      row.total,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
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
