import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';

class CustomerLtvReportPage extends ConsumerWidget {
  const CustomerLtvReportPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Customer LTV Report',
          subtitle: 'Customer Lifetime Value analysis',
        ),
        SizedBox(height: AppSpacing.lg),
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _CustomerLtvTable(),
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

class _CustomerLtvTable extends StatelessWidget {
  const _CustomerLtvTable();

  @override
  Widget build(BuildContext context) {
    final data = [
      (
        name: 'ABC Trading Co.',
        spend: const Money(45000000).format(),
        orders: 24,
        avgOrder: const Money(1875000).format(),
        first: '2023-01-15',
        last: '2024-01-10'
      ),
      (
        name: 'XYZ Restaurants',
        spend: const Money(38500000).format(),
        orders: 19,
        avgOrder: const Money(2026315).format(),
        first: '2023-03-20',
        last: '2024-01-08'
      ),
      (
        name: 'Coffee House Ltd',
        spend: const Money(32100000).format(),
        orders: 15,
        avgOrder: const Money(2140000).format(),
        first: '2023-06-10',
        last: '2024-01-12'
      ),
      (
        name: 'Office Supplies Plus',
        spend: const Money(28750000).format(),
        orders: 12,
        avgOrder: const Money(2395833).format(),
        first: '2023-09-01',
        last: '2024-01-11'
      ),
      (
        name: 'Hotel Services Group',
        spend: const Money(25500000).format(),
        orders: 10,
        avgOrder: const Money(2550000).format(),
        first: '2023-11-15',
        last: '2024-01-09'
      ),
    ];

    return ZxCard(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columns: const [
            DataColumn(label: Text('Customer')),
            DataColumn(label: Text('Total Spend')),
            DataColumn(label: Text('Orders')),
            DataColumn(label: Text('Avg Order')),
            DataColumn(label: Text('First Purchase')),
            DataColumn(label: Text('Last Purchase')),
          ],
          rows: [
            for (final row in data)
              DataRow(
                cells: [
                  DataCell(Text(row.name)),
                  DataCell(Text(row.spend)),
                  DataCell(Text('${row.orders}')),
                  DataCell(Text(row.avgOrder)),
                  DataCell(Text(row.first)),
                  DataCell(Text(row.last)),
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
