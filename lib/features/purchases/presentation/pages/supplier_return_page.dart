import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../domain/entities/purchase_entities.dart';
import '../providers/purchase_providers.dart';

class SupplierReturnPage extends ConsumerStatefulWidget {
  const SupplierReturnPage({required this.purchaseId, super.key});
  final String purchaseId;

  @override
  ConsumerState<SupplierReturnPage> createState() => _SupplierReturnPageState();
}

class _SupplierReturnPageState extends ConsumerState<SupplierReturnPage> {
  final _reasonController = TextEditingController();
  /// variantId -> quantity to return
  final Map<String, int> _quantities = {};
  bool _saving = false;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final purchases = ref.watch(purchasesProvider);

    return purchases.when(
      loading: () => const ZxLoading(),
      error: (error, _) => ZxEmptyState(
        title: 'Could not load purchase',
        message: '$error',
        icon: Icons.error_outline,
      ),
      data: (rows) {
        final matches = rows.where((row) => row.id == widget.purchaseId);
        if (matches.isEmpty) {
          return const ZxEmptyState(
            title: 'Purchase not found',
            message: 'This purchase does not belong to the active business.',
            icon: Icons.local_shipping_outlined,
          );
        }
        final purchase = matches.first;

        if (purchase.status != 'received') {
          return ZxEmptyState(
            title: 'Cannot return',
            message:
                'Stock can only be returned for received purchases. '
                'This purchase has status \'${purchase.status}\'.',
            icon: Icons.block_outlined,
            action: OutlinedButton(
              onPressed: () => context.go('/purchases/${widget.purchaseId}'),
              child: const Text('Back'),
            ),
          );
        }

        // Initialise quantity map to 0 for items that haven't been touched.
        for (final item in purchase.items) {
          _quantities.putIfAbsent(item.variantId, () => 0);
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PageHeader(
              title: 'Return to supplier',
              subtitle: 'PO ${purchase.purchaseNumber} · ${purchase.supplierName}',
              action: OutlinedButton.icon(
                onPressed: () => context.go('/purchases/${widget.purchaseId}'),
                icon: const Icon(Icons.arrow_back),
                label: const Text('Back'),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Expanded(
              child: ListView(
                children: [
                  ZxCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Items to return',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          'Enter how many units to send back. Leave 0 to skip a line.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        for (final item in purchase.items)
                          _LineRow(
                            item: item,
                            current: _quantities[item.variantId] ?? 0,
                            onChange: (qty) => setState(() =>
                                _quantities[item.variantId] = qty),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  ZxCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Return details',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        TextFormField(
                          controller: _reasonController,
                          decoration: const InputDecoration(
                            labelText: 'Reason (required)',
                          ),
                          maxLines: 2,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  FilledButton.icon(
                    onPressed: _saving ? null : () => _submit(context, purchase),
                    icon: _saving
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.undo_outlined),
                    label: const Text('Confirm return'),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _submit(BuildContext context, PurchaseSummary purchase) async {
    final reason = _reasonController.text.trim();
    if (reason.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a reason for the return.')),
      );
      return;
    }
    final lines = <SupplierReturnLineDraft>[];
    for (final item in purchase.items) {
      final qty = _quantities[item.variantId] ?? 0;
      if (qty <= 0) continue;
      if (qty > item.quantityReceived) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Cannot return more than ${item.quantityReceived} '
              'units of ${item.displayName}.',
            ),
          ),
        );
        return;
      }
      lines.add(SupplierReturnLineDraft(
        purchaseItemId: item.purchaseItemId,
        quantity: qty,
      ));
    }
    if (lines.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter at least one quantity to return.')),
      );
      return;
    }

    setState(() => _saving = true);
    final result = await ref.read(purchaseActionsProvider).supplierReturn(
          SupplierReturnDraft(
            purchaseId: widget.purchaseId,
            branchId: purchase.branchId,
            lines: lines,
            reason: reason,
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
          const SnackBar(content: Text('Return recorded.')),
        );
        context.go('/purchases/${widget.purchaseId}');
      },
    );
  }
}

class _LineRow extends StatelessWidget {
  const _LineRow({
    required this.item,
    required this.current,
    required this.onChange,
  });
  final PurchaseSummaryLine item;
  final int current;
  final ValueChanged<int> onChange;

  @override
  Widget build(BuildContext context) {
    final cost = Money(item.unitCostMinor);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.displayName),
                Text(
                  'Received: ${item.quantityReceived} · ${cost.format()}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.remove),
                onPressed: current > 0 ? () => onChange(current - 1) : null,
              ),
              SizedBox(
                width: 36,
                child: Text(
                  '$current',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.add),
                onPressed: current < item.quantityReceived
                    ? () => onChange(current + 1)
                    : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
