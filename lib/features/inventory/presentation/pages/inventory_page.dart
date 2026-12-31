import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../products/presentation/widgets/expiry_chip.dart';
import '../../domain/entities/inventory_entities.dart';
import '../providers/inventory_providers.dart';

class InventoryPage extends ConsumerStatefulWidget {
  const InventoryPage({super.key});

  @override
  ConsumerState<InventoryPage> createState() => _InventoryPageState();
}

class _InventoryPageState extends ConsumerState<InventoryPage> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final session = ref.watch(sessionControllerProvider);
    final items = ref.watch(inventoryListProvider);
    final branches = ref.watch(inventoryBranchesProvider).value ?? const [];
    final selectedBranchId = ref.watch(activeInventoryBranchIdProvider);
    final filter = ref.watch(inventoryFilterProvider);
    final summary = ref.watch(inventorySummaryProvider);
    final canManage = session.can(ZxPermission.manageInventory.code);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: l10n.navInventory,
          subtitle: l10n.inventorySubtitle,
          action: Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              OutlinedButton.icon(
                onPressed: () => context.go('/inventory/movements'),
                icon: const Icon(Icons.history),
                label: Text(l10n.movementHistory),
              ),
              if (canManage)
                OutlinedButton.icon(
                  onPressed: () => context.go('/inventory/transfer'),
                  icon: const Icon(Icons.compare_arrows),
                  label: Text(l10n.transfer),
                ),
              if (canManage)
                FilledButton.icon(
                  onPressed: () => context.go('/inventory/adjust'),
                  icon: const Icon(Icons.tune),
                  label: Text(l10n.adjustStock),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.md,
          children: [
            _Metric(
              label: l10n.sellableVariants,
              value: '${summary.variantCount}',
              icon: Icons.style_outlined,
            ),
            _Metric(
              label: l10n.unitsOnHand,
              value: '${summary.totalQuantity}',
              icon: Icons.inventory_outlined,
            ),
            _Metric(
              label: l10n.lowStock,
              value: '${summary.lowStockCount}',
              icon: Icons.warning_amber_outlined,
              warning: summary.lowStockCount > 0,
            ),
            if (session.can(ZxPermission.viewCostPrices.code))
              _Metric(
                label: l10n.stockValueAtCost,
                value: Money(summary.stockValueMinor).format(),
                icon: Icons.account_balance_wallet_outlined,
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        Row(
          children: [
            SizedBox(
              width: 240,
              child: DropdownButtonFormField<String>(
                initialValue:
                    branches.any((branch) => branch.id == selectedBranchId)
                        ? selectedBranchId
                        : null,
                decoration: InputDecoration(
                  labelText: l10n.branch,
                  prefixIcon: const Icon(Icons.store_outlined),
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
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: TextField(
                controller: _search,
                onChanged: ref.read(inventoryFilterProvider.notifier).setQuery,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: l10n.inventorySearchHint,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            FilterChip(
              label: Text(l10n.lowStockOnly),
              selected: filter.lowStockOnly,
              onSelected: (_) =>
                  ref.read(inventoryFilterProvider.notifier).toggleLowStock(),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        Expanded(
          child: items.when(
            loading: () => const ZxLoading(),
            error: (error, _) => ZxEmptyState(
              title: l10n.inventoryLoadError,
              message: '$error',
              icon: Icons.error_outline,
            ),
            data: (rows) => rows.isEmpty
                ? ZxEmptyState(
                    title: filter.query.isEmpty
                        ? l10n.noInventoryItems
                        : l10n.noMatches,
                    message: filter.query.isEmpty
                        ? l10n.inventoryEmptyHint
                        : l10n.tryInventorySearch,
                    icon: Icons.warehouse_outlined,
                    action: canManage && filter.query.isEmpty
                        ? FilledButton(
                            onPressed: () => context.go('/inventory/adjust'),
                            child: Text(l10n.recordOpeningStock),
                          )
                        : null,
                  )
                : _InventoryTable(
                    items: rows,
                    showCost: session.can(ZxPermission.viewCostPrices.code),
                    canManage: canManage,
                  ),
          ),
        ),
      ],
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    required this.icon,
    this.warning = false,
  });

  final String label;
  final String value;
  final IconData icon;
  final bool warning;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 210,
        child: ZxCard(
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: warning
                    ? Theme.of(context).colorScheme.errorContainer
                    : null,
                child: Icon(
                  icon,
                  color: warning
                      ? Theme.of(context).colorScheme.onErrorContainer
                      : null,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      value,
                      style: Theme.of(context).textTheme.titleLarge,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

class _InventoryTable extends StatelessWidget {
  const _InventoryTable({
    required this.items,
    required this.showCost,
    required this.canManage,
  });

  final List<InventoryItem> items;
  final bool showCost;
  final bool canManage;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return ZxCard(
      padding: EdgeInsets.zero,
      child: SingleChildScrollView(
        child: SizedBox(
          width: double.infinity,
          child: DataTable(
            columns: [
              DataColumn(label: Text(l10n.productVariant)),
              const DataColumn(label: Text('SKU')),
              DataColumn(label: Text(l10n.onHand), numeric: true),
              DataColumn(label: Text(l10n.lowStockLevel), numeric: true),
              if (showCost)
                DataColumn(label: Text(l10n.stockValue), numeric: true),
              DataColumn(label: Text(l10n.status)),
              if (canManage) const DataColumn(label: Text('')),
            ],
            rows: [
              for (final item in items)
                DataRow(
                  cells: [
                    DataCell(
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.displayName,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          if (item.barcode != null)
                            Text(
                              item.barcode!,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                        ],
                      ),
                    ),
                    DataCell(Text(item.sku)),
                    DataCell(
                      Text('${item.quantityOnHand} ${item.unitSymbol}'),
                    ),
                    DataCell(Text('${item.lowStockThreshold}')),
                    if (showCost)
                      DataCell(Text(Money(item.stockValueMinor).format())),
                    DataCell(
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _StockStatus(item: item),
                          if (item.hasExpiry)
                            ExpiryStatusChip(
                              status: item.expiryStatus,
                              expiryDate: item.expiryDate,
                            ),
                        ],
                      ),
                    ),
                    if (canManage)
                      DataCell(
                        IconButton(
                          tooltip: l10n.adjustThisItem,
                          onPressed: () => context.go(
                            '/inventory/adjust?variantId=${item.variantId}',
                          ),
                          icon: const Icon(Icons.tune, size: 19),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StockStatus extends StatelessWidget {
  const _StockStatus({required this.item});
  final InventoryItem item;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final label = item.isOutOfStock
        ? l10n.outOfStock
        : item.isLowStock
            ? l10n.lowStock
            : l10n.inStock;
    final color = item.isOutOfStock
        ? Theme.of(context).colorScheme.error
        : item.isLowStock
            ? Colors.orange.shade800
            : Colors.green.shade700;
    return Chip(
      avatar: Icon(Icons.circle, size: 9, color: color),
      label: Text(label),
      visualDensity: VisualDensity.compact,
    );
  }
}
