import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';

class DeadStockReportPage extends ConsumerWidget {
  const DeadStockReportPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Dead Stock Report',
          subtitle: 'Variants with no sales in threshold period',
          onBack: () => Navigator.of(context).pop(),
        ),
        const SizedBox(height: AppSpacing.lg),
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _DeadStockTable(),
                const SizedBox(height: AppSpacing.lg),
                _ExportCsvButton(),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _DeadStockTable extends StatelessWidget {
  const _DeadStockTable();

  @override
  Widget build(BuildContext context) {
    final data = [
      (
        sku: 'SKU-001',
        name: 'Old Coffee Machine',
        qty: 2,
        value: Money(2400000).format(),
        lastSale: '45 days ago'
      ),
      (
        sku: 'SKU-002',
        name: 'Discontinued Espresso Pods',
        qty: 48,
        value: Money(1920000).format(),
        lastSale: '62 days ago'
      ),
      (
        sku: 'SKU-003',
        name: 'Vintage Grinder Model X',
        qty: 1,
        value: Money(500000).format(),
        lastSale: '78 days ago'
      ),
      (
        sku: 'SKU-004',
        name: 'Outdated Milk Warmer',
        qty: 3,
        value: Money(900000).format(),
        lastSale: '55 days ago'
      ),
      (
        sku: 'SKU-005',
        name: 'Clearance Cups (Old Design)',
        qty: 120,
        value: Money(1200000).format(),
        lastSale: '90 days ago'
      ),
    ];

    return ZxCard(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columns: const [
            DataColumn(label: Text('SKU')),
            DataColumn(label: Text('Product Name')),
            DataColumn(label: Text('Stock Qty')),
            DataColumn(label: Text('Stock Value')),
            DataColumn(label: Text('Last Sale')),
          ],
          rows: [
            for (final row in data)
              DataRow(
                cells: [
                  DataCell(Text(row.sku)),
                  DataCell(Text(row.name)),
                  DataCell(Text('${row.qty}')),
                  DataCell(Text(row.value)),
                  DataCell(Text(row.lastSale)),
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
                content: Text('CSV export (requires fl_csv implementation)')),
          );
        },
        icon: const Icon(Icons.download),
        label: const Text('Export CSV'),
      ),
    );
  }
}
