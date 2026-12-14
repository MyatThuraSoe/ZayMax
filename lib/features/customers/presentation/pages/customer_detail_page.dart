import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../providers/customer_providers.dart';

class CustomerDetailPage extends ConsumerWidget {
  const CustomerDetailPage({required this.customerId, super.key});
  final String customerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(customerDetailProvider(customerId));
    final activity = ref.watch(customerActivityProvider(customerId));
    final canManage = ref
        .watch(sessionControllerProvider)
        .can(ZxPermission.manageCustomers.code);
    return detail.when(
      loading: () => const ZxLoading(),
      error: (error, _) => ZxEmptyState(
        title: 'Could not load customer',
        message: '$error',
      ),
      data: (customer) {
        if (customer == null) {
          return const ZxEmptyState(
            title: 'Customer not found',
            message: 'This customer does not exist in the active business.',
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PageHeader(
              title: customer.name,
              subtitle:
                  customer.phone ?? customer.email ?? 'No contact details',
              action: canManage
                  ? FilledButton.icon(
                      onPressed: () =>
                          context.go('/customers/$customerId/edit'),
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Edit'),
                    )
                  : null,
            ),
            const SizedBox(height: AppSpacing.lg),
            ZxCard(
              child: Wrap(
                spacing: AppSpacing.xxl,
                runSpacing: AppSpacing.md,
                children: [
                  _Fact('Phone', customer.phone ?? '-'),
                  _Fact('Email', customer.email ?? '-'),
                  _Fact('Address', customer.address ?? '-'),
                  _Fact('Status', customer.isActive ? 'Active' : 'Inactive'),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text('Activity', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: AppSpacing.md),
            Expanded(
              child: activity.when(
                loading: () => const ZxLoading(),
                error: (error, _) => Center(child: Text('$error')),
                data: (rows) => rows.isEmpty
                    ? const ZxEmptyState(
                        title: 'No activity',
                        message: 'Orders and account transactions appear here.',
                        icon: Icons.history,
                      )
                    : ListView.separated(
                        itemCount: rows.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (_, index) {
                          final row = rows[index];
                          return ListTile(
                            leading: Icon(
                              row.type == 'order'
                                  ? Icons.shopping_bag_outlined
                                  : Icons.account_balance_wallet_outlined,
                            ),
                            title: Text(row.label),
                            subtitle: Text(row.occurredAt.toLocal().toString()),
                            trailing: Text(Money(row.amountMinor).format()),
                            onTap: row.type == 'order' &&
                                    row.referenceId != null
                                ? () => context.go('/orders/${row.referenceId}')
                                : null,
                          );
                        },
                      ),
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
            const SizedBox(height: 4),
            Text(value),
          ],
        ),
      );
}
