import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../domain/entities/inventory_entities.dart';
import '../providers/inventory_providers.dart';

class StockTransferPage extends ConsumerStatefulWidget {
  const StockTransferPage({super.key});

  @override
  ConsumerState<StockTransferPage> createState() => _StockTransferPageState();
}

class _StockTransferPageState extends ConsumerState<StockTransferPage> {
  final _formKey = GlobalKey<FormState>();
  final _quantity = TextEditingController(text: '1');
  final _note = TextEditingController();
  String? _sourceBranchId;
  String? _destinationBranchId;
  String? _variantId;
  bool _saving = false;

  @override
  void dispose() {
    _quantity.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final branches = ref.watch(inventoryBranchesProvider).value ?? const [];
    _sourceBranchId ??= ref.watch(activeInventoryBranchIdProvider);
    final sourceInventory = ref.watch(allBranchInventoryProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Transfer stock',
          subtitle:
              'Move stock between branches. Source and destination movements are committed together.',
          action: OutlinedButton(
            onPressed: () => context.go('/inventory'),
            child: const Text('Cancel'),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        Expanded(
          child: SingleChildScrollView(
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 700,
                child: ZxCard(
                  child: branches.length < 2
                      ? const ZxEmptyState(
                          title: 'A second branch is required',
                          message:
                              'Stock transfers need two active branches. Add another branch before transferring inventory.',
                          icon: Icons.compare_arrows,
                        )
                      : Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: DropdownButtonFormField<String>(
                                      initialValue: branches.any(
                                        (branch) =>
                                            branch.id == _sourceBranchId,
                                      )
                                          ? _sourceBranchId
                                          : null,
                                      decoration: const InputDecoration(
                                        labelText: 'From branch',
                                        prefixIcon: Icon(Icons.store_outlined),
                                      ),
                                      items: [
                                        for (final branch in branches)
                                          DropdownMenuItem(
                                            value: branch.id,
                                            child: Text(branch.name),
                                          ),
                                      ],
                                      validator: (value) => value == null
                                          ? 'Select a source branch.'
                                          : null,
                                      onChanged: (value) {
                                        if (value == null) return;
                                        setState(() {
                                          _sourceBranchId = value;
                                          _variantId = null;
                                          if (_destinationBranchId == value) {
                                            _destinationBranchId = null;
                                          }
                                        });
                                        ref
                                            .read(
                                              activeInventoryBranchIdProvider
                                                  .notifier,
                                            )
                                            .select(value);
                                      },
                                    ),
                                  ),
                                  const Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: AppSpacing.md,
                                    ),
                                    child: Icon(Icons.arrow_forward),
                                  ),
                                  Expanded(
                                    child: DropdownButtonFormField<String>(
                                      initialValue: branches.any(
                                        (branch) =>
                                            branch.id == _destinationBranchId,
                                      )
                                          ? _destinationBranchId
                                          : null,
                                      decoration: const InputDecoration(
                                        labelText: 'To branch',
                                        prefixIcon: Icon(Icons.store_outlined),
                                      ),
                                      items: [
                                        for (final branch in branches)
                                          if (branch.id != _sourceBranchId)
                                            DropdownMenuItem(
                                              value: branch.id,
                                              child: Text(branch.name),
                                            ),
                                      ],
                                      validator: (value) => value == null
                                          ? 'Select a destination branch.'
                                          : null,
                                      onChanged: (value) => setState(
                                        () => _destinationBranchId = value,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.lg),
                              sourceInventory.when(
                                loading: () => const LinearProgressIndicator(),
                                error: (error, _) => Text('$error'),
                                data: (items) {
                                  final available = items
                                      .where((item) => item.quantityOnHand > 0)
                                      .toList();
                                  return DropdownButtonFormField<String>(
                                    initialValue: available.any(
                                      (item) => item.variantId == _variantId,
                                    )
                                        ? _variantId
                                        : null,
                                    decoration: const InputDecoration(
                                      labelText: 'Product variant',
                                      prefixIcon:
                                          Icon(Icons.inventory_2_outlined),
                                    ),
                                    items: [
                                      for (final item in available)
                                        DropdownMenuItem(
                                          value: item.variantId,
                                          child: Text(
                                            '${item.displayName} · ${item.sku} · available ${item.quantityOnHand}',
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                    ],
                                    validator: (value) => value == null
                                        ? 'Select an in-stock product variant.'
                                        : null,
                                    onChanged: (value) =>
                                        setState(() => _variantId = value),
                                  );
                                },
                              ),
                              const SizedBox(height: AppSpacing.lg),
                              TextFormField(
                                controller: _quantity,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'Quantity to transfer',
                                  prefixIcon: Icon(Icons.numbers),
                                ),
                                validator: (value) {
                                  final number =
                                      int.tryParse(value?.trim() ?? '');
                                  if (number == null || number <= 0) {
                                    return 'Enter a whole number greater than zero.';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: AppSpacing.lg),
                              TextFormField(
                                controller: _note,
                                maxLines: 3,
                                decoration: const InputDecoration(
                                  labelText: 'Transfer note (optional)',
                                  alignLabelWithHint: true,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xl),
                              Align(
                                alignment: Alignment.centerRight,
                                child: FilledButton.icon(
                                  onPressed: _saving ? null : _save,
                                  icon: _saving
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(Icons.compare_arrows),
                                  label: Text(
                                    _saving
                                        ? 'Transferring…'
                                        : 'Complete transfer',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final source = _sourceBranchId;
    final destination = _destinationBranchId;
    final variant = _variantId;
    if (source == null || destination == null || variant == null) return;

    setState(() => _saving = true);
    final result = await ref.read(inventoryActionsProvider).transferStock(
          StockTransferDraft(
            sourceBranchId: source,
            destinationBranchId: destination,
            note: _note.text,
            lines: [
              StockTransferLineDraft(
                variantId: variant,
                quantity: int.parse(_quantity.text.trim()),
              ),
            ],
          ),
        );
    if (!mounted) return;
    setState(() => _saving = false);
    result.fold(
      (failure) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failure.message)),
      ),
      (_) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Stock transfer completed.')),
        );
        context.go('/inventory/movements');
      },
    );
  }
}
