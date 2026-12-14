import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../providers/customer_providers.dart';

class CustomersPage extends ConsumerWidget {
  const CustomersPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canManage = ref
        .watch(sessionControllerProvider)
        .can(ZxPermission.manageCustomers.code);
    final customers = ref.watch(customersProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Customers',
          subtitle: 'Contact details, orders and account history.',
          action: canManage
              ? FilledButton.icon(
                  onPressed: () => context.go('/customers/new'),
                  icon: const Icon(Icons.person_add_alt_1),
                  label: const Text('New customer'),
                )
              : null,
        ),
        const SizedBox(height: AppSpacing.lg),
        ZxSearchField(
          hint: 'Search by name, phone or email',
          onChanged: ref.read(customerSearchProvider.notifier).setQuery,
        ),
        const SizedBox(height: AppSpacing.lg),
        Expanded(
          child: customers.when(
            loading: () => const ZxLoading(),
            error: (error, _) => ZxEmptyState(
              title: 'Could not load customers',
              message: '$error',
              icon: Icons.error_outline,
            ),
            data: (rows) => rows.isEmpty
                ? const ZxEmptyState(
                    title: 'No customers yet',
                    message: 'Create a customer or record a walk-in sale.',
                    icon: Icons.people_outline,
                  )
                : ZxCard(
                    padding: EdgeInsets.zero,
                    child: SingleChildScrollView(
                      child: SizedBox(
                        width: double.infinity,
                        child: DataTable(
                          showCheckboxColumn: false,
                          columns: const [
                            DataColumn(label: Text('Customer')),
                            DataColumn(label: Text('Phone')),
                            DataColumn(label: Text('Orders'), numeric: true),
                            DataColumn(label: Text('Balance'), numeric: true),
                            DataColumn(label: Text('Status')),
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
                                            ? 'Active'
                                            : 'Inactive',
                                      ),
                                      visualDensity: VisualDensity.compact,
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
