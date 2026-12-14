import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../providers/purchase_providers.dart';

class PurchasesPage extends ConsumerWidget {
  const PurchasesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionControllerProvider);
    final purchases = ref.watch(purchasesProvider);
    final canManage = session.can(ZxPermission.managePurchases.code);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Purchases',
          subtitle: 'Supplier orders and stock receiving.',
          action: Wrap(
            spacing: AppSpacing.sm,
            children: [
              OutlinedButton.icon(
                onPressed: () => context.go('/purchases/suppliers'),
                icon: const Icon(Icons.people_alt_outlined),
                label: const Text('Suppliers'),
              ),
              if (canManage)
                FilledButton.icon(
                  onPressed: () => context.go('/purchases/new'),
                  icon: const Icon(Icons.add),
                  label: const Text('New purchase'),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Expanded(
          child: purchases.when(
            loading: () => const ZxLoading(),
            error: (error, _) => ZxEmptyState(
              title: 'Could not load purchases',
              message: '$error',
              icon: Icons.error_outline,
            ),
            data: (rows) => rows.isEmpty
                ? ZxEmptyState(
                    title: 'No purchases yet',
                    message:
                        'Record a supplier purchase to receive stock into a branch.',
                    icon: Icons.local_shipping_outlined,
                    action: canManage
                        ? FilledButton(
                            onPressed: () => context.go('/purchases/new'),
                            child: const Text('New purchase'),
                          )
                        : null,
                  )
                : ZxCard(
                    padding: EdgeInsets.zero,
                    child: SingleChildScrollView(
                      child: SizedBox(
                        width: double.infinity,
                        child: DataTable(
                          showCheckboxColumn: false,
                          columns: const [
                            DataColumn(label: Text('Number')),
                            DataColumn(label: Text('Supplier')),
                            DataColumn(label: Text('Status')),
                            DataColumn(label: Text('Total'), numeric: true),
                            DataColumn(label: Text('Balance'), numeric: true),
                          ],
                          rows: [
                            for (final purchase in rows)
                              DataRow(
                                onSelectChanged: (_) => context.go(
                                  '/purchases/${purchase.id}',
                                ),
                                cells: [
                                  DataCell(Text(purchase.purchaseNumber)),
                                  DataCell(Text(purchase.supplierName)),
                                  DataCell(
                                    _StatusChip(status: purchase.status),
                                  ),
                                  DataCell(
                                    Text(Money(purchase.totalMinor).format()),
                                  ),
                                  DataCell(
                                    Text(Money(purchase.balanceMinor).format()),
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

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final received = status == 'received';
    final color = received ? Colors.green : Colors.orange;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withAlpha(30),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        received ? 'Received' : 'Draft',
        style: TextStyle(color: color, fontWeight: FontWeight.w600),
      ),
    );
  }
}
