import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/undo/undo_service.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../providers/customer_providers.dart';

class CustomersPage extends ConsumerWidget {
  const CustomersPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final canManage = ref
        .watch(sessionControllerProvider)
        .can(ZxPermission.manageCustomers.code);
    final customers = ref.watch(customersProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: l10n.navCustomers,
          subtitle: l10n.customersSubtitle,
          action: canManage
              ? FilledButton.icon(
                  onPressed: () => context.go('/customers/new'),
                  icon: const Icon(Icons.person_add_alt_1),
                  label: Text(l10n.newCustomer),
                )
              : null,
        ),
        const SizedBox(height: AppSpacing.lg),
        ZxSearchField(
          hint: l10n.customerSearchHint,
          onChanged: ref.read(customerSearchProvider.notifier).setQuery,
        ),
        const SizedBox(height: AppSpacing.lg),
        Expanded(
          child: customers.when(
            loading: () => const ZxLoading(),
            error: (error, _) => ZxEmptyState(
              title: l10n.customersLoadError,
              message: '$error',
              icon: Icons.error_outline,
            ),
            data: (rows) => rows.isEmpty
                ? ZxEmptyState(
                    title: l10n.noCustomersYet,
                    message: l10n.customersEmptyHint,
                    icon: Icons.people_outline,
                  )
                : ZxCard(
                    padding: EdgeInsets.zero,
                    child: SingleChildScrollView(
                      child: SizedBox(
                        width: double.infinity,
                        child: DataTable(
                          showCheckboxColumn: false,
                          columns: [
                            DataColumn(label: Text(l10n.customer)),
                            DataColumn(label: Text(l10n.phone)),
                            DataColumn(label: Text(l10n.orders), numeric: true),
                            DataColumn(
                              label: Text(l10n.balance),
                              numeric: true,
                            ),
                            DataColumn(label: Text(l10n.status)),
                            if (canManage)
                              const DataColumn(
                                label: SizedBox.shrink(),
                              ),
                          ],
                          rows: [
                            for (final customer in rows)
                              DataRow(
                                onSelectChanged: (_) =>
                                    context.go('/customers/${customer.id}'),
                                cells: [
                                  DataCell(Text(customer.name)),
                                  DataCell(Text(customer.phone ?? '-')),
                                  DataCell(Text('${customer.orderCount}')),
                                  DataCell(
                                    Text(Money(customer.balanceMinor).format()),
                                  ),
                                  DataCell(
                                    Chip(
                                      label: Text(
                                        customer.isActive
                                            ? l10n.active
                                            : l10n.inactive,
                                      ),
                                      visualDensity: VisualDensity.compact,
                                    ),
                                  ),
                                  if (canManage)
                                    DataCell(
                                      IconButton(
                                        tooltip: l10n.delete,
                                        icon: const Icon(Icons.delete_outline),
                                        onPressed: () => showUndoDeleteSnackBar(
                                          context: context,
                                          ref: ref,
                                          key: 'customer:${customer.id}',
                                          message: l10n.deletedItem(
                                            customer.name,
                                          ),
                                          commit: () => ref
                                              .read(
                                                customerActionsProvider,
                                              )
                                              .deleteCustomer(customer.id),
                                          restore: () => ref
                                              .read(
                                                customerActionsProvider,
                                              )
                                              .restoreCustomer(
                                                customer.id,
                                              ),
                                        ),
                                      ),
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
