import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../providers/order_providers.dart';

class OrdersPage extends ConsumerWidget {
  const OrdersPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orders = ref.watch(ordersProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Orders',
          subtitle: 'Facebook, Messenger, phone and other recorded orders.',
          action: FilledButton.icon(
            onPressed: () => context.go('/orders/new'),
            icon: const Icon(Icons.add_shopping_cart),
            label: const Text('New order'),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Expanded(
          child: orders.when(
            loading: () => const ZxLoading(),
            error: (error, _) => ZxEmptyState(
              title: 'Could not load orders',
              message: '$error',
            ),
            data: (rows) => rows.isEmpty
                ? const ZxEmptyState(
                    title: 'No orders yet',
                    message:
                        'Record an order from Facebook, Messenger or phone.',
                    icon: Icons.shopping_bag_outlined,
                  )
                : ZxCard(
                    padding: EdgeInsets.zero,
                    child: SingleChildScrollView(
                      child: SizedBox(
                        width: double.infinity,
                        child: DataTable(
                          showCheckboxColumn: false,
                          columns: const [
                            DataColumn(label: Text('Order')),
                            DataColumn(label: Text('Customer')),
                            DataColumn(label: Text('Source')),
                            DataColumn(label: Text('Status')),
                            DataColumn(label: Text('Payment')),
                            DataColumn(label: Text('Total'), numeric: true),
                          ],
                          rows: [
                            for (final order in rows)
                              DataRow(
                                onSelectChanged: (_) =>
                                    context.go('/orders/${order.id}'),
                                cells: [
                                  DataCell(Text(order.orderNumber)),
                                  DataCell(Text(order.customerName ?? '-')),
                                  DataCell(Text(order.source)),
                                  DataCell(Chip(label: Text(order.status))),
                                  DataCell(Text(order.paymentStatus)),
                                  DataCell(
                                    Text(Money(order.totalMinor).format()),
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
}
