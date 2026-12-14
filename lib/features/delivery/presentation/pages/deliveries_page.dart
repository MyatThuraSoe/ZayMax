import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../providers/delivery_providers.dart';

class DeliveriesPage extends ConsumerWidget {
  const DeliveriesPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final deliveries = ref.watch(deliveriesProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PageHeader(
          title: 'Deliveries',
          subtitle: 'Shipments created from recorded orders.',
        ),
        const SizedBox(height: AppSpacing.lg),
        Expanded(
          child: deliveries.when(
            loading: () => const ZxLoading(),
            error: (error, _) => ZxEmptyState(
              title: 'Could not load deliveries',
              message: '$error',
            ),
            data: (rows) => rows.isEmpty
                ? const ZxEmptyState(
                    title: 'No deliveries yet',
                    message:
                        'Open an order with a delivery address to create one.',
                    icon: Icons.local_shipping_outlined,
                  )
                : ZxCard(
                    padding: EdgeInsets.zero,
                    child: SingleChildScrollView(
                      child: SizedBox(
                        width: double.infinity,
                        child: DataTable(
                          showCheckboxColumn: false,
                          columns: const [
                            DataColumn(label: Text('Delivery')),
                            DataColumn(label: Text('Order')),
                            DataColumn(label: Text('Recipient')),
                            DataColumn(label: Text('Courier')),
                            DataColumn(label: Text('Status')),
                          ],
                          rows: [
                            for (final delivery in rows)
                              DataRow(
                                onSelectChanged: (_) =>
                                    context.go('/deliveries/${delivery.id}'),
                                cells: [
                                  DataCell(Text(delivery.deliveryNumber)),
                                  DataCell(Text(delivery.orderNumber)),
                                  DataCell(Text(delivery.recipientName)),
                                  DataCell(Text(delivery.courierName ?? '-')),
                                  DataCell(Chip(label: Text(delivery.status))),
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
