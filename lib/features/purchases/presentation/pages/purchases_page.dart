import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../providers/purchase_providers.dart';

class PurchasesPage extends ConsumerWidget {
  const PurchasesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final session = ref.watch(sessionControllerProvider);
    final purchases = ref.watch(purchasesProvider);
    final canManage = session.can(ZxPermission.managePurchases.code);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: l10n.navPurchases,
          subtitle: l10n.purchasesSubtitle,
          action: Wrap(
            spacing: AppSpacing.sm,
            children: [
              OutlinedButton.icon(
                onPressed: () => context.go('/purchases/suppliers'),
                icon: const Icon(Icons.people_alt_outlined),
                label: Text(l10n.suppliers),
              ),
              if (canManage)
                FilledButton.icon(
                  onPressed: () => context.go('/purchases/new'),
                  icon: const Icon(Icons.add),
                  label: Text(l10n.newPurchase),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Expanded(
          child: purchases.when(
            loading: () => const ZxLoading(),
            error: (error, _) => ZxEmptyState(
              title: l10n.purchasesLoadError,
              message: '$error',
              icon: Icons.error_outline,
            ),
            data: (rows) => rows.isEmpty
                ? ZxEmptyState(
                    title: l10n.noPurchasesYet,
                    message: l10n.purchasesEmptyHint,
                    icon: Icons.local_shipping_outlined,
                    action: canManage
                        ? FilledButton(
                            onPressed: () => context.go('/purchases/new'),
                            child: Text(l10n.newPurchase),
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
                          columns: [
                            DataColumn(label: Text(l10n.number)),
                            DataColumn(label: Text(l10n.supplier)),
                            DataColumn(label: Text(l10n.status)),
                            DataColumn(label: Text(l10n.total), numeric: true),
                            DataColumn(
                              label: Text(l10n.balance),
                              numeric: true,
                            ),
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
    final l10n = AppLocalizations.of(context)!;
    final received = status == 'received';
    final color = received ? Colors.green : Colors.orange;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withAlpha(30),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        received ? l10n.received : l10n.draft,
        style: TextStyle(color: color, fontWeight: FontWeight.w600),
      ),
    );
  }
}
