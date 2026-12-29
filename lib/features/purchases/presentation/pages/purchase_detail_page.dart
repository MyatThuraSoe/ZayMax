import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../domain/entities/purchase_entities.dart';
import '../providers/purchase_providers.dart';

class PurchaseDetailPage extends ConsumerWidget {
  const PurchaseDetailPage({required this.purchaseId, super.key});
  final String purchaseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final purchases = ref.watch(purchasesProvider);
    final detail = ref.watch(purchaseDetailProvider(purchaseId));
    final session = ref.watch(sessionControllerProvider);
    final canManage = session.can(ZxPermission.managePurchases.code);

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
        final draft = purchase.status == 'draft';
        final actions = ref.read(purchaseActionsProvider);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PageHeader(
              title: purchase.purchaseNumber,
              subtitle:
                  '${purchase.supplierName} · ${purchase.status.toUpperCase()}',
              action: Wrap(
                spacing: AppSpacing.sm,
                children: [
                  if (canManage && draft) ...[
                    FilledButton.icon(
                      onPressed: () async {
                        final result = await actions.receive(purchaseId);
                        if (!context.mounted) return;
                        result.fold(
                          (failure) =>
                              ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(failure.message)),
                          ),
                          (_) => ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Stock received.')),
                          ),
                        );
                      },
                      icon: const Icon(Icons.download_done_outlined),
                      label: const Text('Receive all'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _showReceiveDialog(
                        context,
                        ref,
                        purchaseId,
                        detail.value?.lines ?? const [],
                      ),
                      icon: const Icon(Icons.playlist_add_check),
                      label: const Text('Receive selected'),
                    ),
                    if (detail.value?.lines.any(
                          (line) =>
                              line.quantityReceived > 0 &&
                              line.quantityReceived < line.quantityOrdered,
                        ) ==
                        true)
                      OutlinedButton.icon(
                        onPressed: () =>
                            _showCloseShortDialog(context, ref, purchaseId),
                        icon: const Icon(Icons.assignment_turned_in_outlined),
                        label: const Text('Close short'),
                      ),
                  ],
                  if (canManage && received)
                    OutlinedButton.icon(
                      onPressed: () =>
                          context.go('/purchases/$purchaseId/return'),
                      icon: const Icon(Icons.undo_outlined),
                      label: const Text('Return to supplier'),
                    ),
                  if (canManage)
                    OutlinedButton.icon(
                      onPressed: () =>
                          _showPaymentDialog(context, ref, purchase.id),
                      icon: const Icon(Icons.payment_outlined),
                      label: const Text('Record payment'),
                    ),
                  OutlinedButton.icon(
                    onPressed: () => context.go('/purchases'),
                    icon: const Icon(Icons.arrow_back),
                    label: const Text('Back'),
                  ),
                ],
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
                          'Items',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        detail.when(
                          loading: () => const Padding(
                            padding: EdgeInsets.all(AppSpacing.md),
                            child: ZxLoading(),
                          ),
                          error: (error, _) =>
                              Text('Could not load items: $error'),
                          data: (value) {
                            if (value == null || value.lines.isEmpty) {
                              return const Text('This purchase has no items.');
                            }

                            return SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: DataTable(
                                columns: const [
                                  DataColumn(label: Text('Product')),
                                  DataColumn(
                                    label: Text('Ordered'),
                                    numeric: true,
                                  ),
                                  DataColumn(
                                    label: Text('Received'),
                                    numeric: true,
                                  ),
                                  DataColumn(
                                    label: Text('Returned'),
                                    numeric: true,
                                  ),
                                  DataColumn(
                                    label: Text('Cost'),
                                    numeric: true,
                                  ),
                                  DataColumn(
                                    label: Text('Total'),
                                    numeric: true,
                                  ),
                                ],
                                rows: [
                                  for (final line in value.lines)
                                    DataRow(
                                      cells: [
                                        DataCell(Text(line.displayName)),
                                        DataCell(
                                          Text('${line.quantityOrdered}'),
                                        ),
                                        DataCell(
                                          Text('${line.quantityReceived}'),
                                        ),
                                        DataCell(
                                          Text('${line.quantityReturned}'),
                                        ),
                                        DataCell(
                                          Text(
                                            Money(line.unitCostMinor).format(),
                                          ),
                                        ),
                                        DataCell(
                                          Text(
                                            Money(line.lineTotalMinor).format(),
                                          ),
                                        ),
                                      ],
                                    ),
                                ],
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  ZxCard(
                    child: Column(
                      children: [
                        _summaryRow(
                          context,
                          'Total',
                          Money(purchase.totalMinor).format(),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        _summaryRow(
                          context,
                          'Paid',
                          Money(purchase.amountPaidMinor).format(),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        _summaryRow(
                          context,
                          'Balance',
                          Money(purchase.balanceMinor).format(),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showReceiveDialog(
    BuildContext context,
    WidgetRef ref,
    String purchaseId,
    List<PurchaseDetailLine> lines,
  ) async {
    if (lines.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Purchase items are not loaded yet.')),
      );
      return;
    }
    final controllers = {
      for (final line in lines)
        line.variantId: TextEditingController(text: '0'),
    };
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Receive selected items'),
        content: SizedBox(
          width: 520,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final line in lines)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${line.displayName} · '
                          '${line.quantityReceived}/${line.quantityOrdered}',
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      SizedBox(
                        width: 90,
                        child: TextField(
                          controller: controllers[line.variantId],
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Quantity',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Receive'),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      for (final controller in controllers.values) {
        controller.dispose();
      }
      return;
    }
    final receiveLines = <PurchaseReceiveLineDraft>[];
    for (final line in lines) {
      final quantity =
          int.tryParse(controllers[line.variantId]?.text.trim() ?? '0') ?? 0;
      if (quantity > 0) {
        receiveLines.add(
          PurchaseReceiveLineDraft(
            variantId: line.variantId,
            quantity: quantity,
          ),
        );
      }
    }
    for (final controller in controllers.values) {
      controller.dispose();
    }
    if (receiveLines.isEmpty) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter at least one quantity.')),
      );
      return;
    }
    final result = await ref.read(purchaseActionsProvider).receiveItems(
          PurchaseReceiveDraft(
            purchaseId: purchaseId,
            lines: receiveLines,
            idempotencyKey: const Uuid().v4(),
          ),
        );
    if (!context.mounted) return;
    result.fold(
      (failure) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failure.message)),
      ),
      (_) => ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selected stock received.')),
      ),
    );
  }

  Widget _summaryRow(BuildContext context, String label, String value) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: Theme.of(context).textTheme.titleMedium),
          Text(value),
        ],
      );

  void _showCloseShortDialog(
    BuildContext context,
    WidgetRef ref,
    String purchaseId,
  ) {
    final reasonController = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Close purchase short'),
        content: TextField(
          controller: reasonController,
          decoration: const InputDecoration(
            labelText: 'Reason',
            hintText: 'Required',
          ),
          autofocus: true,
          minLines: 2,
          maxLines: 4,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final reason = reasonController.text.trim();
              if (reason.isEmpty) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(content: Text('A close reason is required.')),
                );
                return;
              }
              final result = await ref.read(purchaseActionsProvider).closeShort(
                    PurchaseCloseDraft(
                      purchaseId: purchaseId,
                      reason: reason,
                      idempotencyKey: const Uuid().v4(),
                    ),
                  );
              if (!ctx.mounted) return;
              Navigator.pop(ctx);
              result.fold(
                (failure) => ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(failure.message)),
                ),
                (_) => ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Purchase closed short.')),
                ),
              );
            },
            child: const Text('Close short'),
          ),
        ],
      ),
    );
  }

  void _showPaymentDialog(
    BuildContext context,
    WidgetRef ref,
    String purchaseId,
  ) {
    final amountController = TextEditingController();
    final idempotencyKey = const Uuid().v4();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Record payment'),
        content: TextField(
          controller: amountController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Amount (K)'),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final amount = int.tryParse(amountController.text);
              if (amount == null || amount <= 0) return;
              final result = await ref.read(purchaseActionsProvider).pay(
                    purchaseId: purchaseId,
                    amountMinor: amount,
                    idempotencyKey: idempotencyKey,
                  );
              if (!ctx.mounted) return;
              Navigator.pop(ctx);
              result.fold(
                (failure) => ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(failure.message)),
                ),
                (_) => ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Payment recorded.')),
                ),
              );
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}
