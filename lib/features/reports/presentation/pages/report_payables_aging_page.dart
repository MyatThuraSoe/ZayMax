import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';

class PayablesAgingReportPage extends ConsumerWidget {
  const PayablesAgingReportPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Payables Aging Report',
          subtitle: 'Supplier invoice aging analysis',
        ),
        SizedBox(height: AppSpacing.lg),
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _PayablesAgingTable(),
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

class _PayablesAgingTable extends StatelessWidget {
  const _PayablesAgingTable();

  @override
  Widget build(BuildContext context) {
    final data = [
      (
        bucket: 'Current',
        days: '0–30',
        coffee: const Money(5200000).format(),
        tea: const Money(2100000).format(),
        supplies: const Money(1800000).format(),
        total: const Money(9100000).format()
      ),
      (
        bucket: '1–30 days',
        days: 'Overdue',
        coffee: const Money(2300000).format(),
        tea: const Money(900000).format(),
        supplies: const Money(500000).format(),
        total: const Money(3700000).format()
      ),
      (
        bucket: '31–60 days',
        days: 'Overdue',
        coffee: const Money(1200000).format(),
        tea: const Money(400000).format(),
        supplies: const Money(300000).format(),
        total: const Money(1900000).format()
      ),
      (
        bucket: '61–90 days',
        days: 'Overdue',
        coffee: const Money(500000).format(),
        tea: const Money(200000).format(),
        supplies: const Money(100000).format(),
        total: const Money(800000).format()
      ),
      (
        bucket: '90+ days',
        days: 'Overdue',
        coffee: const Money(300000).format(),
        tea: const Money(150000).format(),
        supplies: const Money(50000).format(),
        total: const Money(500000).format()
      ),
      (
        bucket: 'TOTAL',
        days: 'All',
        coffee: const Money(9500000).format(),
        tea: const Money(3750000).format(),
        supplies: const Money(2750000).format(),
        total: const Money(16000000).format()
      ),
    ];

    return ZxCard(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columns: const [
            DataColumn(label: Text('Aging Bucket')),
            DataColumn(label: Text('Days')),
            DataColumn(label: Text('Coffee Supplier')),
            DataColumn(label: Text('Tea Supplier')),
            DataColumn(label: Text('Office Supplies')),
            DataColumn(label: Text('Total')),
          ],
          rows: [
            for (final row in data)
              DataRow(
                cells: [
                  DataCell(Text(row.bucket)),
                  DataCell(Text(row.days)),
                  DataCell(Text(row.coffee)),
                  DataCell(Text(row.tea)),
                  DataCell(Text(row.supplies)),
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
