import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../domain/entities/order_entities.dart';
import '../providers/order_providers.dart';

class OrderDetailPage extends ConsumerWidget {
  const OrderDetailPage({required this.orderId, super.key});
  final String orderId;

  Future<void> _transition(
    BuildContext context,
    WidgetRef ref,
    OrderStatus status,
  ) async {
    final result =
        await ref.read(orderActionsProvider).transition(orderId, status);
    if (!context.mounted) return;
    result.fold(
      (failure) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failure.message)),
      ),
      (_) => ref.invalidate(orderDetailProvider(orderId)),
    );
  }

  Future<void> _pay(BuildContext context, WidgetRef ref, int balance) async {
    final idempotencyKey = const Uuid().v4();
    final controller = TextEditingController(text: '$balance');
    final amount = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Record payment'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Amount (Ks)'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(context, int.tryParse(controller.text)),
            child: const Text('Record'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (amount == null) return;
    final result = await ref
        .read(orderActionsProvider)
        .pay(orderId, amount, idempotencyKey);
    if (!context.mounted) return;
    result.fold(
      (failure) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failure.message)),
      ),
      (_) => ref.invalidate(orderDetailProvider(orderId)),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(orderDetailProvider(orderId));
    return detail.when(
      loading: () => const ZxLoading(),
      error: (error, _) =>
          ZxEmptyState(title: 'Could not load order', message: '$error'),
      data: (order) {
        if (order == null) {
          return const ZxEmptyState(
            title: 'Order not found',
            message: 'The order does not exist.',
          );
        }
        final status = OrderStatus.fromCode(order.summary.status);
        final next = switch (status) {
          OrderStatus.draft => OrderStatus.confirmed,
          OrderStatus.confirmed => OrderStatus.preparing,
          OrderStatus.preparing => OrderStatus.ready,
          OrderStatus.ready => OrderStatus.completed,
          _ => null,
        };
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PageHeader(
              title: order.summary.orderNumber,
              subtitle: '${order.summary.source} · ${status.label}',
              action: Wrap(
                spacing: AppSpacing.sm,
                children: [
                  if (order.summary.balanceMinor > 0 &&
                      status != OrderStatus.cancelled)
                    OutlinedButton.icon(
                      onPressed: () =>
                          _pay(context, ref, order.summary.balanceMinor),
                      icon: const Icon(Icons.payments_outlined),
                      label: const Text('Record payment'),
                    ),
                  if (next != null)
                    FilledButton(
                      onPressed: () => _transition(context, ref, next),
                      child: Text(
                        next == OrderStatus.confirmed
                            ? 'Confirm & reserve stock'
                            : 'Mark ${next.label}',
                      ),
                    ),
                  if (status != OrderStatus.completed &&
                      status != OrderStatus.cancelled)
                    TextButton(
                      onPressed: () =>
                          _transition(context, ref, OrderStatus.cancelled),
                      child: const Text('Cancel order'),
                    ),
                  if (order.deliveryAddress != null &&
                      status != OrderStatus.cancelled)
                    OutlinedButton.icon(
                      onPressed: () =>
                          context.go('/deliveries/new?orderId=$orderId'),
                      icon: const Icon(Icons.local_shipping_outlined),
                      label: const Text('Create delivery'),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            ZxCard(
              child: Wrap(
                spacing: AppSpacing.xxl,
                runSpacing: AppSpacing.md,
                children: [
                  _Fact('Customer', order.summary.customerName ?? '-'),
                  _Fact(
                    'Payment',
                    '${order.summary.paymentStatus} · ${Money(order.summary.balanceMinor).format()} due',
                  ),
                  _Fact('Recipient', order.recipientName ?? '-'),
                  _Fact('Phone', order.recipientPhone ?? '-'),
                  _Fact('Address', order.deliveryAddress ?? '-'),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Expanded(
              child: ZxCard(
                padding: EdgeInsets.zero,
                child: SingleChildScrollView(
                  child: SizedBox(
                    width: double.infinity,
                    child: DataTable(
                      columns: const [
                        DataColumn(label: Text('Item')),
                        DataColumn(label: Text('SKU')),
                        DataColumn(label: Text('Qty'), numeric: true),
                        DataColumn(label: Text('Price'), numeric: true),
                        DataColumn(label: Text('Total'), numeric: true),
                      ],
                      rows: [
                        for (final line in order.lines)
                          DataRow(
                            cells: [
                              DataCell(Text(line.name)),
                              DataCell(Text(line.sku)),
                              DataCell(Text('${line.quantity}')),
                              DataCell(
                                Text(Money(line.unitPriceMinor).format()),
                              ),
                              DataCell(
                                Text(Money(line.lineTotalMinor).format()),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                'Order total: ${Money(order.summary.totalMinor).format()}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value);
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: 220,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            Text(value),
          ],
        ),
      );
}
