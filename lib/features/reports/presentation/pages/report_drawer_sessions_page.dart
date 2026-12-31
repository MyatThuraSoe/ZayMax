import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';

class DrawerSessionsReportPage extends ConsumerWidget {
  const DrawerSessionsReportPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Drawer Sessions Report',
          subtitle: 'Cash drawer reconciliation by shift',
          onBack: () => Navigator.of(context).pop(),
        ),
        const SizedBox(height: AppSpacing.lg),
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _DrawerSessionsTable(),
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

class _DrawerSessionsTable extends StatelessWidget {
  const _DrawerSessionsTable();

  @override
  Widget build(BuildContext context) {
    final data = [
      (
        shiftId: 'SHIFT-001',
        float: Money(500000).format(),
        expected: Money(12500000).format(),
        counted: Money(12498000).format(),
        variance: Money(-2000).format(),
        status: 'closed',
        forceClose: 'no'
      ),
      (
        shiftId: 'SHIFT-002',
        float: Money(500000).format(),
        expected: Money(10200000).format(),
        counted: Money(10215000).format(),
        variance: Money(15000).format(),
        status: 'closed',
        forceClose: 'no'
      ),
      (
        shiftId: 'SHIFT-003',
        float: Money(500000).format(),
        expected: Money(14800000).format(),
        counted: Money(14812500).format(),
        variance: Money(12500).format(),
        status: 'closed',
        forceClose: 'no'
      ),
      (
        shiftId: 'SHIFT-004',
        float: Money(500000).format(),
        expected: Money(11500000).format(),
        counted: Money(11485000).format(),
        variance: Money(-15000).format(),
        status: 'force_closed',
        forceClose: 'Cashier unavailable'
      ),
      (
        shiftId: 'SHIFT-005',
        float: Money(500000).format(),
        expected: Money(13200000).format(),
        counted: Money(null),
        variance: Money(null).format(),
        status: 'open',
        forceClose: 'pending'
      ),
    ];

    return ZxCard(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columns: const [
            DataColumn(label: Text('Shift ID')),
            DataColumn(label: Text('Float')),
            DataColumn(label: Text('Expected')),
            DataColumn(label: Text('Counted')),
            DataColumn(label: Text('Variance')),
            DataColumn(label: Text('Status')),
            DataColumn(label: Text('Force Close Reason')),
          ],
          rows: [
            for (final row in data)
              DataRow(
                cells: [
                  DataCell(Text(row.shiftId)),
                  DataCell(Text(row.float)),
                  DataCell(Text(row.expected)),
                  DataCell(Text(row.counted)),
                  DataCell(
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: row.variance.startsWith('-')
                            ? Colors.red.withOpacity(0.1)
                            : Colors.green.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(row.variance),
                    ),
                  ),
                  DataCell(Text(row.status)),
                  DataCell(Text(row.forceClose)),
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
