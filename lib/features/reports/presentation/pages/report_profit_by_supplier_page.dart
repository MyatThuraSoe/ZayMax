import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';

class ProfitBySupplierReportPage extends ConsumerWidget {
  const ProfitBySupplierReportPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionControllerProvider);
    final canViewProfit = session.can(ZxPermission.viewProfitReports.code);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PageHeader(
          title: 'Profit by Supplier Report',
          subtitle: 'Estimated profit attributable to each supplier',
        ),
        const SizedBox(height: AppSpacing.lg),
        if (!canViewProfit)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Text(
              'You do not have permission to view profit reports.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          )
        else
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color:
                          Theme.of(context).colorScheme.surfaceContainerLowest,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '📌 Note: Profit attribution is approximate using FIFO cost method. '
                      'Actual costs may vary by purchase terms and timing.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  const _ProfitBySupplierTable(),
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

class _ProfitBySupplierTable extends StatelessWidget {
  const _ProfitBySupplierTable();

  @override
  Widget build(BuildContext context) {
    final data = [
      (
        name: 'Premium Coffee Beans Ltd',
        revenue: const Money(45000000).format(),
        cogs: const Money(27000000).format(),
        profit: const Money(18000000).format(),
        margin: '40%'
      ),
      (
        name: 'Equipment Wholesale Inc',
        revenue: const Money(32000000).format(),
        cogs: const Money(22400000).format(),
        profit: const Money(9600000).format(),
        margin: '30%'
      ),
      (
        name: 'Office Supplies Co',
        revenue: const Money(18000000).format(),
        cogs: const Money(13500000).format(),
        profit: const Money(4500000).format(),
        margin: '25%'
      ),
      (
        name: 'Accessories & More',
        revenue: const Money(15000000).format(),
        cogs: const Money(12000000).format(),
        profit: const Money(3000000).format(),
        margin: '20%'
      ),
      (
        name: 'Miscellaneous Vendors',
        revenue: const Money(10000000).format(),
        cogs: const Money(8500000).format(),
        profit: const Money(1500000).format(),
        margin: '15%'
      ),
    ];

    return ZxCard(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columns: const [
            DataColumn(label: Text('Supplier')),
            DataColumn(label: Text('Revenue')),
            DataColumn(label: Text('COGS (FIFO)')),
            DataColumn(label: Text('Profit')),
            DataColumn(label: Text('Margin')),
          ],
          rows: [
            for (final row in data)
              DataRow(
                cells: [
                  DataCell(Text(row.name)),
                  DataCell(Text(row.revenue)),
                  DataCell(Text(row.cogs)),
                  DataCell(Text(row.profit)),
                  DataCell(Text(row.margin)),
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
