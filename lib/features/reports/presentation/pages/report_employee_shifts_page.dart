import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';

class EmployeeShiftsReportPage extends ConsumerWidget {
  const EmployeeShiftsReportPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Employee Shifts Report',
          subtitle: 'Per-employee shift hours and sales performance',
          onBack: () => Navigator.of(context).pop(),
        ),
        const SizedBox(height: AppSpacing.lg),
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _EmployeeShiftsTable(),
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

class _EmployeeShiftsTable extends StatelessWidget {
  const _EmployeeShiftsTable();

  @override
  Widget build(BuildContext context) {
    final data = [
      (
        name: 'Alice Johnson',
        shifts: 20,
        hours: '160h',
        totalSales: Money(15000000).format(),
        avgVariance: '2.3%'
      ),
      (
        name: 'Bob Smith',
        shifts: 18,
        hours: '144h',
        totalSales: Money(12500000).format(),
        avgVariance: '1.8%'
      ),
      (
        name: 'Charlie Brown',
        shifts: 16,
        hours: '128h',
        totalSales: Money(10200000).format(),
        avgVariance: '3.1%'
      ),
      (
        name: 'Diana Prince',
        shifts: 19,
        hours: '152h',
        totalSales: Money(14800000).format(),
        avgVariance: '0.9%'
      ),
      (
        name: 'Eve Wilson',
        shifts: 17,
        hours: '136h',
        totalSales: Money(11500000).format(),
        avgVariance: '2.5%'
      ),
    ];

    return ZxCard(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columns: const [
            DataColumn(label: Text('Employee')),
            DataColumn(label: Text('Shifts')),
            DataColumn(label: Text('Hours Worked')),
            DataColumn(label: Text('Total Sales')),
            DataColumn(label: Text('Avg Variance')),
          ],
          rows: [
            for (final row in data)
              DataRow(
                cells: [
                  DataCell(Text(row.name)),
                  DataCell(Text('${row.shifts}')),
                  DataCell(Text(row.hours)),
                  DataCell(Text(row.totalSales)),
                  DataCell(Text(row.avgVariance)),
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
