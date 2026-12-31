import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../products/presentation/providers/product_providers.dart';
import '../../domain/entities/price_list_entities.dart';
import '../providers/price_list_providers.dart';

class PriceListsPage extends ConsumerWidget {
  const PriceListsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canManage = ref
        .watch(sessionControllerProvider)
        .can(ZxPermission.managePriceLists.code);
    final priceLists = ref.watch(priceListsProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Price lists',
          subtitle:
              'The active price list overrides variant selling prices at the POS.',
          action: canManage
              ? FilledButton.icon(
                  onPressed: () => _openEditor(context, ref, null),
                  icon: const Icon(Icons.add),
                  label: const Text('New price list'),
                )
              : null,
        ),
        const SizedBox(height: AppSpacing.lg),
        Expanded(
          child: priceLists.when(
            loading: () => const ZxLoading(),
            error: (error, _) => ZxEmptyState(
              title: 'Could not load price lists',
              message: '$error',
              icon: Icons.error_outline,
            ),
            data: (rows) => rows.isEmpty
                ? ZxEmptyState(
                    title: 'No price lists yet',
                    message:
                        'Create a price list to set promotional or wholesale prices per product.',
                    icon: Icons.sell_outlined,
                    action: canManage
                        ? FilledButton(
                            onPressed: () => _openEditor(context, ref, null),
                            child: const Text('New price list'),
                          )
                        : null,
                  )
                : ListView.separated(
                    itemCount: rows.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, index) {
                      final list = rows[index];
                      return ZxCard(
                        child: Row(
                          children: [
                            RadioGroup<bool>(
                              groupValue: list.isActive,
                              onChanged: (_) {
                                if (canManage) {
                                  _setActive(
                                    context,
                                    ref,
                                    list,
                                    !list.isActive,
                                  );
                                }
                              },
                              child: const Radio<bool>(value: true),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          list.name,
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      const SizedBox(width: AppSpacing.sm),
                                      if (list.isActive)
                                        Chip(
                                          label: const Text('Active'),
                                          backgroundColor:
                                              Colors.green.shade100,
                                          visualDensity: VisualDensity.compact,
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${list.itemCount} product(s)  •  Updated '
                                    '${_date(list.updatedAt)}',
                                    style:
                                        Theme.of(context).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            if (canManage) ...[
                              TextButton(
                                onPressed: () => _setActive(
                                  context,
                                  ref,
                                  list,
                                  !list.isActive,
                                ),
                                child: Text(
                                  list.isActive ? 'Deactivate' : 'Activate',
                                ),
                              ),
                              IconButton(
                                tooltip: 'Edit',
                                onPressed: () =>
                                    _openEditor(context, ref, list),
                                icon: const Icon(Icons.edit_outlined),
                              ),
                              IconButton(
                                tooltip: 'Delete',
                                onPressed: () => _delete(context, ref, list),
                                icon: const Icon(Icons.delete_outline),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }
}

Future<void> _setActive(
  BuildContext context,
  WidgetRef ref,
  PriceListSummary list,
  bool active,
) async {
  final result =
      await ref.read(priceListActionsProvider).setActive(list.id, active);
  if (!context.mounted) return;
  result.fold(
    (failure) => _snack(context, failure.message),
    (_) => _snack(
      context,
      active
          ? '${list.name} is now the active price list.'
          : '${list.name} deactivated.',
    ),
  );
}

Future<void> _delete(
  BuildContext context,
  WidgetRef ref,
  PriceListSummary list,
) async {
  final result = await ref.read(priceListActionsProvider).delete(list.id);
  if (!context.mounted) return;
  result.fold(
    (failure) => _snack(context, failure.message),
    (_) => ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${list.name} deleted.'),
        duration: const Duration(seconds: 5),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => ref.read(priceListActionsProvider).restore(list.id),
        ),
      ),
    ),
  );
}

void _snack(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message)),
  );
}

String _date(DateTime value) {
  final local = value.toLocal();
  return '${local.year}-${local.month.toString().padLeft(2, '0')}-'
      '${local.day.toString().padLeft(2, '0')}';
}

Future<void> _openEditor(
  BuildContext context,
  WidgetRef ref,
  PriceListSummary? existing,
) async {
  final saved = await showDialog<bool>(
    context: context,
    builder: (_) => _PriceListEditorDialog(existing: existing),
  );
  if (saved == true && context.mounted) {
    _snack(
      context,
      existing == null ? 'Price list created.' : 'Price list updated.',
    );
  }
}

class _PriceListEditorDialog extends ConsumerStatefulWidget {
  const _PriceListEditorDialog({this.existing});
  final PriceListSummary? existing;

  @override
  ConsumerState<_PriceListEditorDialog> createState() =>
      _PriceListEditorDialogState();
}

class _PriceListEditorDialogState
    extends ConsumerState<_PriceListEditorDialog> {
  late final TextEditingController _name;
  late bool _isActive;
  final List<_ItemRow> _items = [];
  List<PriceListItemDetail> _loadedItems = const [];
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.existing?.name ?? '');
    _isActive = widget.existing?.isActive ?? true;
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    for (final item in _items) {
      item.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final existing = widget.existing;
    if (existing == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    final organizationId = ref.read(sessionControllerProvider).business?.id;
    if (organizationId == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    final detail = await ref.read(priceListRepositoryProvider).priceListDetail(
          organizationId: organizationId,
          priceListId: existing.id,
        );
    if (!mounted) return;
    setState(() {
      _loadedItems = detail?.items ?? const [];
      _isActive = detail?.isActive ?? existing.isActive;
      _items
        ..clear()
        ..addAll([
          for (final item in _loadedItems)
            _ItemRow(
              variantId: item.variantId,
              label: '${item.displayName} (${item.sku})',
              basePriceMinor: item.basePriceMinor,
              price: TextEditingController(
                text: (item.priceMinor / 100).toStringAsFixed(2),
              ),
            ),
        ]);
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final products = ref.watch(productListProvider).value ?? const [];
    final variants = <({String id, String label, int basePriceMinor})>[
      for (final product in products)
        for (final variant in product.variants)
          (
            id: variant.id,
            label: '${product.name} (${variant.sku})',
            basePriceMinor: variant.sellingPriceMinor,
          ),
    ];
    final used = _items.map((item) => item.variantId).toSet();
    final available =
        variants.where((variant) => !used.contains(variant.id)).toList();

    return AlertDialog(
      title: Text(
        widget.existing == null ? 'New price list' : 'Edit price list',
      ),
      content: SizedBox(
        width: 640,
        child: _loading
            ? const SizedBox(height: 140, child: ZxLoading())
            : SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _name,
                      decoration:
                          const InputDecoration(labelText: 'Price list name'),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Active price list'),
                      subtitle: const Text(
                        'Activating this list deactivates the others.',
                      ),
                      value: _isActive,
                      onChanged: (value) => setState(() => _isActive = value),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Products (${_items.length})',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    if (_items.isEmpty)
                      Text(
                        'No products added yet.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    for (var index = 0; index < _items.length; index++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 4,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _items[index].label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    'Base ${Money(_items[index].basePriceMinor).format()}',
                                    style:
                                        Theme.of(context).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            SizedBox(
                              width: 130,
                              child: TextField(
                                controller: _items[index].price,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                decoration: const InputDecoration(
                                  labelText: 'Price',
                                  isDense: true,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Remove product',
                              onPressed: () => setState(() {
                                _items.removeAt(index).dispose();
                              }),
                              icon: const Icon(Icons.remove_circle_outline),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: AppSpacing.sm),
                    if (available.isNotEmpty)
                      DropdownButtonFormField<String>(
                        key: ValueKey('add-${_items.length}'),
                        decoration: const InputDecoration(
                          labelText: 'Add product',
                          prefixIcon: Icon(Icons.add),
                        ),
                        items: [
                          for (final variant in available)
                            DropdownMenuItem(
                              value: variant.id,
                              child: Text(
                                variant.label,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (variantId) {
                          if (variantId == null) return;
                          final variant = available.firstWhere(
                            (item) => item.id == variantId,
                          );
                          setState(() {
                            _items.add(
                              _ItemRow(
                                variantId: variant.id,
                                label: variant.label,
                                basePriceMinor: variant.basePriceMinor,
                                price: TextEditingController(
                                  text: (variant.basePriceMinor / 100)
                                      .toStringAsFixed(2),
                                ),
                              ),
                            );
                          });
                        },
                      ),
                  ],
                ),
              ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving || _loading ? null : _save,
          child: Text(_saving ? 'Saving…' : 'Save price list'),
        ),
      ],
    );
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      _snack(context, 'Enter a name for the price list.');
      return;
    }
    final items = <PriceListItemDraft>[];
    for (final item in _items) {
      final minor = _parseMoney(item.price.text);
      if (minor == null || minor < 0) {
        _snack(
          context,
          'Enter a valid price of zero or more for ${item.label}.',
        );
        return;
      }
      items.add(
        PriceListItemDraft(variantId: item.variantId, priceMinor: minor),
      );
    }
    setState(() => _saving = true);
    final result = await ref.read(priceListActionsProvider).save(
          PriceListDraft(
            id: widget.existing?.id,
            name: name,
            isActive: _isActive,
            items: items,
          ),
        );
    if (!mounted) return;
    setState(() => _saving = false);
    result.fold(
      (failure) => _snack(context, failure.message),
      (_) => Navigator.pop(context, true),
    );
  }
}

int? _parseMoney(String input) {
  final text = input.trim().replaceAll(',', '');
  if (text.isEmpty) return null;
  final value = double.tryParse(text);
  if (value == null || value.isNaN || value.isInfinite) return null;
  return (value * 100).round();
}

class _ItemRow {
  _ItemRow({
    required this.variantId,
    required this.label,
    required this.basePriceMinor,
    required this.price,
  });

  final String variantId;
  final String label;
  final int basePriceMinor;
  final TextEditingController price;

  void dispose() => price.dispose();
}
