import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../domain/entities/inventory_entities.dart';
import '../providers/inventory_providers.dart';

class StockMovementsPage extends ConsumerWidget {
  const StockMovementsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final movements = ref.watch(stockMovementsProvider);
    final branches = ref.watch(inventoryBranchesProvider).value ?? const [];
    final branchId = ref.watch(activeInventoryBranchIdProvider);
    final filter = ref.watch(movementFilterProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Stock movement history',
          subtitle:
              'Append-only inventory ledger. Corrections create new movements instead of editing history.',
          action: OutlinedButton(
            onPressed: () => context.go('/inventory'),
            child: const Text('Back to inventory'),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        Row(
          children: [
            SizedBox(
              width: 240,
              child: DropdownButtonFormField<String>(
                initialValue: branches.any((branch) => branch.id == branchId)
                    ? branchId
                    : null,
                decoration: const InputDecoration(labelText: 'Branch'),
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
            const SizedBox(width: AppSpacing.md),
            SizedBox(
              width: 260,
              child: DropdownButtonFormField<StockMovementType?>(
                initialValue: filter.type,
                decoration: const InputDecoration(labelText: 'Movement type'),
                items: [
                  const DropdownMenuItem(
                    value: null,
                    child: Text('All movement types'),
                  ),
                  for (final type in StockMovementType.values)
                    DropdownMenuItem(value: type, child: Text(type.label)),
                ],
                onChanged: ref.read(movementFilterProvider.notifier).setType,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        Expanded(
          child: movements.when(
            loading: () => const ZxLoading(),
            error: (error, _) => ZxEmptyState(
              title: 'Could not load movement history',
              message: '$error',
              icon: Icons.error_outline,
            ),
            data: (rows) => rows.isEmpty
                ? const ZxEmptyState(
                    title: 'No stock movements yet',
                    message:
                        'Opening stock, adjustments, transfers, sales and purchases will appear here.',
                    icon: Icons.history,
                  )
                : _MovementTable(movements: rows),
          ),
        ),
      ],
    );
  }
}

class _MovementTable extends StatelessWidget {
  const _MovementTable({required this.movements});
  final List<StockMovementDetail> movements;

  @override
  Widget build(BuildContext context) => ZxCard(
        padding: EdgeInsets.zero,
        child: SingleChildScrollView(
          child: SizedBox(
            width: double.infinity,
            child: DataTable(
              columns: const [
                DataColumn(label: Text('Date')),
                DataColumn(label: Text('Product / variant')),
                DataColumn(label: Text('Type')),
                DataColumn(label: Text('Change'), numeric: true),
                DataColumn(label: Text('Balance'), numeric: true),
                DataColumn(label: Text('Reason / reference')),
                DataColumn(label: Text('Recorded by')),
              ],
              rows: [
                for (final movement in movements)
                  DataRow(
                    cells: [
                      DataCell(Text(_formatDate(movement.createdAt))),
                      DataCell(
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              movement.displayName,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            Text(
                              movement.sku,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      DataCell(Text(movement.type.label)),
                      DataCell(
                        Text(
                          movement.quantityDelta > 0
                              ? '+${movement.quantityDelta}'
                              : '${movement.quantityDelta}',
                          style: TextStyle(
                            color: movement.quantityDelta > 0
                                ? Colors.green.shade700
                                : Theme.of(context).colorScheme.error,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      DataCell(Text('${movement.quantityAfter}')),
                      DataCell(
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (movement.referenceType == 'stock_adjustment' ||
                                movement.type ==
                                    StockMovementType.adjustmentIncrease ||
                                movement.type ==
                                    StockMovementType.adjustmentDecrease)
                              Chip(
                                visualDensity: VisualDensity.compact,
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                                label: Text(
                                  StockAdjustmentReasonCode.fromCode(
                                    movement.reasonCode,
                                  ).label,
                                ),
                              )
                            else
                              Text(movement.reason ?? '-'),
                            if (movement.note != null &&
                                movement.note!.trim().isNotEmpty)
                              Text(
                                movement.note!,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                          ],
                        ),
                      ),
                      DataCell(Text(movement.createdByName ?? 'System')),
                    ],
                  ),
              ],
            ),
          ),
        ),
      );

  String _formatDate(DateTime value) {
    final local = value.toLocal();
    final date =
        '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')}';
    final time =
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
    return '$date $time';
  }
}
