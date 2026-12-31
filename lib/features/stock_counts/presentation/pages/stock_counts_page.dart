import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../inventory/presentation/providers/inventory_providers.dart';
import '../../../products/presentation/providers/product_providers.dart';
import '../../domain/entities/stock_count_entities.dart';
import '../providers/stock_count_providers.dart';

class StockCountsPage extends ConsumerWidget {
  const StockCountsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionControllerProvider);
    final sheets = ref.watch(stockCountsProvider);
    final branches = ref.watch(inventoryBranchesProvider).value ?? const [];
    final branchId = ref.watch(activeInventoryBranchIdProvider);
    final canManage = session.can(
      'manage_stock_counts',
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Stock counts',
          subtitle:
              'Cycle counting with ABC scheduling, snapshot variances and ledger-backed approval.',
          action: Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              OutlinedButton.icon(
                onPressed: branchId == null
                    ? null
                    : () async {
                        final result = await ref
                            .read(stockCountActionsProvider)
                            .generateDueCounts(branchId);
                        if (!context.mounted) return;
                        result.fold(
                          (failure) =>
                              ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(failure.message)),
                          ),
                          (ids) => ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                ids.isEmpty
                                    ? 'No stock counts are due.'
                                    : 'Created ${ids.length} due count sheet(s).',
                              ),
                            ),
                          ),
                        );
                      },
                icon: const Icon(Icons.event_repeat_outlined),
                label: const Text('Generate due counts'),
              ),
              if (canManage)
                FilledButton.icon(
                  onPressed: branchId == null
                      ? null
                      : () async {
                          final id = await showDialog<String>(
                            context: context,
                            builder: (_) => _CreateStockCountDialog(
                              branchId: branchId,
                            ),
                          );
                          if (id != null && context.mounted) {
                            context.go('/stock-counts/$id');
                          }
                        },
                  icon: const Icon(Icons.add),
                  label: const Text('New count'),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Row(
          children: [
            SizedBox(
              width: 260,
              child: DropdownButtonFormField<String>(
                initialValue: branches.any((branch) => branch.id == branchId)
                    ? branchId
                    : null,
                decoration: const InputDecoration(
                  labelText: 'Branch',
                  prefixIcon: Icon(Icons.store_outlined),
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
          child: sheets.when(
            loading: () => const ZxLoading(),
            error: (error, _) => ZxEmptyState(
              title: 'Could not load stock counts',
              message: '$error',
              icon: Icons.error_outline,
            ),
            data: (rows) => rows.isEmpty
                ? const ZxEmptyState(
                    title: 'No stock counts yet',
                    message:
                        'Create a count sheet or generate the counts due by ABC class.',
                    icon: Icons.fact_check_outlined,
                  )
                : ZxCard(
                    padding: EdgeInsets.zero,
                    child: SingleChildScrollView(
                      child: SizedBox(
                        width: double.infinity,
                        child: DataTable(
                          columns: const [
                            DataColumn(label: Text('Scope')),
                            DataColumn(label: Text('Branch')),
                            DataColumn(label: Text('Status')),
                            DataColumn(label: Text('Progress')),
                            DataColumn(
                              label: Text('Variance value'),
                              numeric: true,
                            ),
                            DataColumn(label: Text('Created')),
                          ],
                          rows: [
                            for (final sheet in rows)
                              DataRow(
                                onSelectChanged: (_) => context.go(
                                  '/stock-counts/${sheet.id}',
                                ),
                                cells: [
                                  DataCell(
                                    Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          sheet.scopeDescription,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        if (sheet.createdByName != null)
                                          Text(
                                            'By ${sheet.createdByName}',
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall,
                                          ),
                                      ],
                                    ),
                                  ),
                                  DataCell(Text(sheet.branchName)),
                                  DataCell(_StatusChip(status: sheet.status)),
                                  DataCell(
                                    Text(
                                      '${sheet.countedLineCount}/${sheet.lineCount}'
                                      ' counted  •  ${sheet.differingLineCount} differing',
                                    ),
                                  ),
                                  DataCell(
                                    Text(
                                      Money(sheet.totalVarianceValueMinor)
                                          .format(),
                                    ),
                                  ),
                                  DataCell(
                                    Text(
                                      _date(sheet.createdAt),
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
        ),
      ],
    );
  }

  String _date(DateTime value) {
    final local = value.toLocal();
    return '${local.year}-${local.month.toString().padLeft(2, '0')}-'
        '${local.day.toString().padLeft(2, '0')}';
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});
  final StockCountStatus status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (background, foreground) = switch (status) {
      StockCountStatus.draft => (
          scheme.surfaceContainerHighest,
          scheme.onSurfaceVariant,
        ),
      StockCountStatus.counting => (
          Colors.blue.shade50,
          Colors.blue.shade800,
        ),
      StockCountStatus.submitted => (
          Colors.orange.shade100,
          Colors.orange.shade900,
        ),
      StockCountStatus.approved => (
          Colors.green.shade100,
          Colors.green.shade800,
        ),
      StockCountStatus.rejected => (
          scheme.errorContainer,
          scheme.onErrorContainer,
        ),
    };
    return Chip(
      label: Text(status.label),
      backgroundColor: background,
      labelStyle: TextStyle(color: foreground),
      visualDensity: VisualDensity.compact,
    );
  }
}

class _CreateStockCountDialog extends ConsumerStatefulWidget {
  const _CreateStockCountDialog({required this.branchId});
  final String branchId;

  @override
  ConsumerState<_CreateStockCountDialog> createState() =>
      _CreateStockCountDialogState();
}

class _CreateStockCountDialogState
    extends ConsumerState<_CreateStockCountDialog> {
  StockCountScope _scope = StockCountScope.all;
  String? _categoryId;
  String _abcClass = 'A';
  final Set<String> _selected = {};
  final _description = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(categoriesProvider).value ?? const [];
    final inventory = ref.watch(allBranchInventoryProvider).value ?? const [];
    return AlertDialog(
      title: const Text('New stock count'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<StockCountScope>(
                initialValue: _scope,
                decoration: const InputDecoration(labelText: 'Scope'),
                items: [
                  for (final scope in StockCountScope.values)
                    DropdownMenuItem(value: scope, child: Text(scope.label)),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _scope = value);
                },
              ),
              const SizedBox(height: AppSpacing.md),
              if (_scope == StockCountScope.category)
                DropdownButtonFormField<String>(
                  initialValue: _categoryId,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: [
                    for (final category in categories)
                      DropdownMenuItem(
                        value: category.id,
                        child: Text(category.name),
                      ),
                  ],
                  onChanged: (value) => setState(() => _categoryId = value),
                ),
              if (_scope == StockCountScope.abcClass)
                DropdownButtonFormField<String>(
                  initialValue: _abcClass,
                  decoration: const InputDecoration(labelText: 'ABC class'),
                  items: const [
                    DropdownMenuItem(value: 'A', child: Text('Class A')),
                    DropdownMenuItem(value: 'B', child: Text('Class B')),
                    DropdownMenuItem(value: 'C', child: Text('Class C')),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _abcClass = value);
                  },
                ),
              if (_scope == StockCountScope.manual) ...[
                const Text('Select products'),
                const SizedBox(height: AppSpacing.sm),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 280),
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final item in inventory)
                        CheckboxListTile(
                          dense: true,
                          value: _selected.contains(item.variantId),
                          title: Text(item.displayName),
                          subtitle: Text('${item.sku} · on hand '
                              '${item.quantityOnHand}'),
                          onChanged: (checked) => setState(() {
                            if (checked == true) {
                              _selected.add(item.variantId);
                            } else {
                              _selected.remove(item.variantId);
                            }
                          }),
                        ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: _description,
                decoration: const InputDecoration(
                  labelText: 'Description (optional)',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _create,
          child: Text(_saving ? 'Creating…' : 'Create'),
        ),
      ],
    );
  }

  Future<void> _create() async {
    setState(() => _saving = true);
    final draft = StockCountDraft(
      branchId: widget.branchId,
      scopeType: _scope,
      scopeValue: switch (_scope) {
        StockCountScope.all => null,
        StockCountScope.category => _categoryId,
        StockCountScope.abcClass => _abcClass,
        StockCountScope.manual => null,
      },
      scopeDescription: _description.text.trim(),
      variantIds: _selected.toList(),
    );
    final result = await ref.read(stockCountActionsProvider).createSheet(draft);
    if (!mounted) return;
    setState(() => _saving = false);
    result.fold(
      (failure) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failure.message)),
      ),
      (id) => Navigator.pop(context, id),
    );
  }
}
