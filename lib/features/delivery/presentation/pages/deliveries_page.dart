import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../providers/delivery_providers.dart';

class DeliveriesPage extends ConsumerWidget {
  const DeliveriesPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final deliveries = ref.watch(deliveriesProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: l10n.navDeliveries,
          subtitle: l10n.deliveriesSubtitle,
        ),
        const SizedBox(height: AppSpacing.lg),
        Expanded(
          child: deliveries.when(
            loading: () => const ZxLoading(),
            error: (error, _) => ZxEmptyState(
              title: l10n.deliveriesLoadError,
              message: '$error',
            ),
            data: (rows) => rows.isEmpty
                ? ZxEmptyState(
                    title: l10n.noDeliveriesYet,
                    message: l10n.deliveriesEmptyHint,
                    icon: Icons.local_shipping_outlined,
                  )
                : ZxCard(
                    padding: EdgeInsets.zero,
                    child: SingleChildScrollView(
                      child: SizedBox(
                        width: double.infinity,
                        child: DataTable(
                          showCheckboxColumn: false,
                          columns: [
                            DataColumn(label: Text(l10n.delivery)),
                            DataColumn(label: Text(l10n.order)),
                            DataColumn(label: Text(l10n.recipient)),
                            DataColumn(label: Text(l10n.courier)),
                            DataColumn(label: Text(l10n.status)),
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
