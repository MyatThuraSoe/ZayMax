import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../domain/entities/inventory_entities.dart';
import '../providers/inventory_providers.dart';

class StockAdjustmentPage extends ConsumerStatefulWidget {
  const StockAdjustmentPage({this.initialVariantId, super.key});

  final String? initialVariantId;

  @override
  ConsumerState<StockAdjustmentPage> createState() =>
      _StockAdjustmentPageState();
}

class _StockAdjustmentPageState extends ConsumerState<StockAdjustmentPage> {
  final _formKey = GlobalKey<FormState>();
  final _counted = TextEditingController();
  final _reason = TextEditingController();
  final _note = TextEditingController();
  String? _variantId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _variantId = widget.initialVariantId;
  }

  @override
  void dispose() {
    _counted.dispose();
    _reason.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final branchId = ref.watch(activeInventoryBranchIdProvider);
    final branches = ref.watch(inventoryBranchesProvider).value ?? const [];
    final inventory = ref.watch(allBranchInventoryProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Adjust stock',
          subtitle:
              'Enter the physical count. ZayMax records the difference as an immutable stock movement.',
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
                width: 620,
                child: ZxCard(
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        DropdownButtonFormField<String>(
                          initialValue:
                              branches.any((branch) => branch.id == branchId)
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
                          validator: (value) => value == null
                              ? 'Select the branch being counted.'
                              : null,
                          onChanged: (value) {
                            if (value == null) return;
                            ref
                                .read(activeInventoryBranchIdProvider.notifier)
                                .select(value);
                            setState(() => _variantId = null);
                          },
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        inventory.when(
                          loading: () => const LinearProgressIndicator(),
                          error: (error, _) => Text('$error'),
                          data: (items) => DropdownButtonFormField<String>(
                            initialValue: items.any(
                              (item) => item.variantId == _variantId,
                            )
                                ? _variantId
                                : null,
                            decoration: const InputDecoration(
                              labelText: 'Product variant',
                              prefixIcon: Icon(Icons.inventory_2_outlined),
                            ),
                            items: [
                              for (final item in items)
                                DropdownMenuItem(
                                  value: item.variantId,
                                  child: Text(
                                    '${item.displayName} · ${item.sku} · current ${item.quantityOnHand}',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            validator: (value) => value == null
                                ? 'Select a product variant.'
                                : null,
                            onChanged: (value) =>
                                setState(() => _variantId = value),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        TextFormField(
                          controller: _counted,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Physical counted quantity',
                            prefixIcon: Icon(Icons.numbers),
                            helperText:
                                'Use 0 when no stock is physically present.',
                          ),
                          validator: (value) {
                            final number = int.tryParse(value?.trim() ?? '');
                            if (number == null || number < 0) {
                              return 'Enter a whole number of zero or more.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        TextFormField(
                          controller: _reason,
                          decoration: const InputDecoration(
                            labelText: 'Reason',
                            prefixIcon: Icon(Icons.fact_check_outlined),
                            hintText: 'Opening balance, stock take, damage…',
                          ),
                          validator: (value) =>
                              value == null || value.trim().isEmpty
                                  ? 'Explain why stock is changing.'
                                  : null,
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        TextFormField(
                          controller: _note,
                          maxLines: 3,
                          decoration: const InputDecoration(
                            labelText: 'Note (optional)',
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
                                : const Icon(Icons.save_outlined),
                            label: Text(
                              _saving ? 'Saving…' : 'Record adjustment',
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
    final branchId = ref.read(activeInventoryBranchIdProvider);
    final variantId = _variantId;
    if (branchId == null || variantId == null) return;

    setState(() => _saving = true);
    final result = await ref.read(inventoryActionsProvider).applyAdjustment(
          StockAdjustmentDraft(
            branchId: branchId,
            variantId: variantId,
            countedQuantity: int.parse(_counted.text.trim()),
            reason: _reason.text,
            note: _note.text,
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
          const SnackBar(content: Text('Stock adjustment recorded.')),
        );
        context.go('/inventory/movements');
      },
    );
  }
}
