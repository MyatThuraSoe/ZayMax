import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../providers/purchase_providers.dart';

class PurchaseDetailPage extends ConsumerWidget {
  const PurchaseDetailPage({required this.purchaseId, super.key});
  final String purchaseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final purchases = ref.watch(purchasesProvider);
    return purchases.when(
      loading: () => const ZxLoading(),
      error: (error, _) => ZxEmptyState(
        title: 'Could not load purchase',
        message: '$error',
        icon: Icons.error_outline,
      ),
      data: (rows) {
        final matches = rows.where((row) => row.id == purchaseId);
        if (matches.isEmpty) {
          return const ZxEmptyState(
            title: 'Purchase not found',
            message: 'This purchase does not belong to the active business.',
            icon: Icons.local_shipping_outlined,
          );
        }
        final purchase = matches.first;
        final received = purchase.status == 'received';
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PageHeader(
              title: purchase.purchaseNumber,
              subtitle: '${purchase.supplierName} · '
                  '${received ? 'Received' : 'Draft'}',
              action: OutlinedButton.icon(
                onPressed: () => context.go('/purchases'),
                icon: const Icon(Icons.arrow_back),
                label: const Text('All purchases'),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            ZxCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _MetaRow(label: 'Total', value: Money(purchase.totalMinor).format()),
                  _MetaRow(
                    label: 'Paid',
                    value: Money(purchase.amountPaidMinor).format(),
                  ),
                  _MetaRow(
                    label: 'Balance',
                    value: Money(purchase.balanceMinor).format(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Wrap(
              spacing: AppSpacing.sm,
              children: [
                if (!received)
                  FilledButton.icon(
                    onPressed: () => _receive(context, ref),
                    icon: const Icon(Icons.inventory_outlined),
                    label: const Text('Receive stock'),
                  ),
                if (purchase.balanceMinor > 0)
                  OutlinedButton.icon(
                    onPressed: () =>
                        _pay(context, ref, purchase.balanceMinor),
                    icon: const Icon(Icons.payments_outlined),
                    label: const Text('Record payment'),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }

  Future<void> _receive(BuildContext context, WidgetRef ref) async {
    final result = await ref.read(purchaseActionsProvider).receive(purchaseId);
    if (!context.mounted) return;
    result.fold(
      (failure) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failure.message)),
      ),
      (_) => ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Stock received.')),
      ),
    );
  }

  Future<void> _pay(
    BuildContext context,
    WidgetRef ref,
    int balanceMinor,
  ) async {
    final controller = TextEditingController(text: '$balanceMinor');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Record payment'),
        content: ZxTextField(
          controller: controller,
          label: 'Amount',
          keyboardType: TextInputType.number,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final amount = int.tryParse(controller.text) ?? 0;
    final result = await ref.read(purchaseActionsProvider).pay(
          purchaseId: purchaseId,
          amountMinor: amount,
        );
    if (!context.mounted) return;
    result.fold(
      (failure) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failure.message)),
      ),
      (_) => ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Payment recorded.')),
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(child: Text(label)),
            Text(value, style: Theme.of(context).textTheme.titleMedium),
          ],
        ),
      );
}
