import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../providers/order_providers.dart';

class OrdersPage extends ConsumerWidget {
  const OrdersPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final orders = ref.watch(ordersProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: l10n.navOrders,
          subtitle: l10n.ordersSubtitle,
          action: FilledButton.icon(
            onPressed: () => context.go('/orders/new'),
            icon: const Icon(Icons.add_shopping_cart),
            label: Text(l10n.newOrder),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Expanded(
          child: orders.when(
            loading: () => const ZxLoading(),
            error: (error, _) => ZxEmptyState(
              title: l10n.ordersLoadError,
              message: '$error',
            ),
            data: (rows) => rows.isEmpty
                ? ZxEmptyState(
                    title: l10n.noOrdersYet,
                    message: l10n.ordersEmptyHint,
                    icon: Icons.shopping_bag_outlined,
                  )
                : ZxCard(
                    padding: EdgeInsets.zero,
                    child: SingleChildScrollView(
                      child: SizedBox(
                        width: double.infinity,
                        child: DataTable(
                          showCheckboxColumn: false,
                          columns: [
                            DataColumn(label: Text(l10n.order)),
                            DataColumn(label: Text(l10n.customer)),
                            DataColumn(label: Text(l10n.source)),
                            DataColumn(label: Text(l10n.status)),
                            DataColumn(label: Text(l10n.payment)),
                            DataColumn(label: Text(l10n.total), numeric: true),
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
