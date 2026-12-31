import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../inventory/presentation/providers/inventory_providers.dart';
import '../../../products/domain/services/expiry_status.dart';
import '../../../products/presentation/widgets/expiry_chip.dart';
import '../providers/report_providers.dart';

class ExpiringStockReportPage extends ConsumerStatefulWidget {
  const ExpiringStockReportPage({super.key});

  @override
  ConsumerState<ExpiringStockReportPage> createState() =>
      _ExpiringStockReportPageState();
}

class _ExpiringStockReportPageState
    extends ConsumerState<ExpiringStockReportPage> {
  int _days = 30;

  @override
  Widget build(BuildContext context) {
    final rows = ref.watch(expiringStockReportProvider(_days));
    final branchId = ref.watch(activeInventoryBranchIdProvider);
    final branches = ref.watch(inventoryBranchesProvider).value ?? const [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Back to reports',
              onPressed: () => context.go('/reports'),
              icon: const Icon(Icons.arrow_back),
            ),
            const SizedBox(width: AppSpacing.sm),
            const Expanded(
              child: PageHeader(
                title: 'Expiring stock',
                subtitle:
                    'In-stock variants with an expiry date inside the selected window.',
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.md,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 7, label: Text('7 days')),
                ButtonSegment(value: 30, label: Text('30 days')),
                ButtonSegment(value: 60, label: Text('60 days')),
                ButtonSegment(value: 90, label: Text('90 days')),
              ],
              selected: {_days},
              onSelectionChanged: (selection) =>
                  setState(() => _days = selection.first),
            ),
            if (branches.length > 1)
              SizedBox(
                width: 240,
                child: DropdownButtonFormField<String>(
                  initialValue: branchId,
                  decoration: const InputDecoration(
                    labelText: 'Branch',
                    isDense: true,
                  ),
                  items: [
                    for (final branch in branches)
                      DropdownMenuItem(
                        value: branch.id,
                        child: Text(branch.name),
                      ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      ref
                          .read(activeInventoryBranchIdProvider.notifier)
                          .select(value);
                    }
                  },
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        Expanded(
          child: rows.when(
            loading: () => const ZxLoading(),
            error: (error, _) => ZxEmptyState(
              title: 'Could not load expiring stock',
              message: '$error',
              icon: Icons.error_outline,
            ),
            data: (items) {
              if (items.isEmpty) {
                return ZxEmptyState(
                  title: 'Nothing expiring soon',
                  message:
                      'No in-stock variants expire within the next $_days days.',
                  icon: Icons.event_available_outlined,
                );
              }
              final totalValue = items.fold<int>(
                0,
                (sum, item) => sum + item.stockValueMinor,
              );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: AppSpacing.lg,
                    runSpacing: AppSpacing.sm,
                    children: [
                      _Metric(
                        label: 'Expiring items',
                        value: '${items.length}',
                      ),
                      _Metric(
                        label: 'Stock value at risk',
                        value: Money(totalValue).format(),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Expanded(
                    child: ZxCard(
                      padding: EdgeInsets.zero,
                      child: SingleChildScrollView(
                        child: SizedBox(
                          width: double.infinity,
                          child: DataTable(
                            columns: const [
                              DataColumn(label: Text('Product / variant')),
                              DataColumn(label: Text('SKU')),
                              DataColumn(label: Text('Expiry date')),
                              DataColumn(label: Text('Status')),
                              DataColumn(
                                label: Text('On hand'),
                                numeric: true,
                              ),
                              DataColumn(
                                label: Text('Stock value'),
                                numeric: true,
                              ),
                            ],
                            rows: [
                              for (final item in items)
                                DataRow(
                                  cells: [
                                    DataCell(Text(item.displayName)),
                                    DataCell(Text(item.sku)),
                                    DataCell(Text(_date(item.expiryDate))),
                                    DataCell(
                                      ExpiryStatusChip(
                                        status: ExpiryRules.statusFor(
                                          item.expiryDate,
                                        ),
                                        expiryDate: item.expiryDate,
                                      ),
                                    ),
                                    DataCell(Text('${item.quantityOnHand}')),
                                    DataCell(
                                      Text(
                                        Money(item.stockValueMinor).format(),
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  String _date(DateTime value) =>
      '${value.year}-${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 2),
          Text(value, style: Theme.of(context).textTheme.titleMedium),
        ],
      );
}
