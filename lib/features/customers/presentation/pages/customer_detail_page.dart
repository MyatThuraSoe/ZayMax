import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/utils/money.dart';
import '../../domain/entities/customer_entities.dart';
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
    final session = ref.watch(sessionControllerProvider);
    final canManage = session.can(ZxPermission.manageCustomers.code);
    final canSettle =
        session.can(ZxPermission.processSales.code) && session.branch != null;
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
                  _Fact(
                      'Account balance', Money(customer.balanceMinor).format()),
                  _Fact('Credit limit',
                      Money(customer.creditLimitMinor).format()),
                ],
              ),
            ),
            if (canSettle && customer.balanceMinor > 0) ...[
              const SizedBox(height: AppSpacing.md),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.icon(
                  onPressed: () async {
                    final payment = await showDialog<CustomerPaymentDraft>(
                      context: context,
                      builder: (_) => _CustomerPaymentDialog(
                        branchId: session.branch?.id ?? '',
                        balanceMinor: customer.balanceMinor,
                      ),
                    );
                    if (payment == null || !context.mounted) return;
                    final result = await ref
                        .read(customerActionsProvider)
                        .recordPayment(customerId, payment);
                    if (!context.mounted) return;
                    result.fold(
                      (failure) => ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(failure.message)),
                      ),
                      (_) {
                        ref.invalidate(customerDetailProvider(customerId));
                        ref.invalidate(customerActivityProvider(customerId));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Payment recorded.')),
                        );
                      },
                    );
                  },
                  icon: const Icon(Icons.payments_outlined),
                  label: const Text('Record payment'),
                ),
              ),
            ],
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

class _CustomerPaymentDialog extends StatefulWidget {
  const _CustomerPaymentDialog({
    required this.branchId,
    required this.balanceMinor,
  });

  final String branchId;
  final int balanceMinor;

  @override
  State<_CustomerPaymentDialog> createState() => _CustomerPaymentDialogState();
}

class _CustomerPaymentDialogState extends State<_CustomerPaymentDialog> {
  final _amount = TextEditingController();
  final _reference = TextEditingController();
  String _method = 'cash';

  @override
  void dispose() {
    _amount.dispose();
    _reference.dispose();
    super.dispose();
  }

  void _submit() {
    final amount = int.tryParse(_amount.text.trim());
    if (amount == null || amount <= 0 || amount > widget.balanceMinor) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Enter an amount within the outstanding balance.')),
      );
      return;
    }
    Navigator.of(context).pop(
      CustomerPaymentDraft(
        branchId: widget.branchId,
        amountMinor: amount,
        paymentMethod: _method,
        idempotencyKey: const Uuid().v4(),
        reference: _reference.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Record customer payment'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Outstanding: ${Money(widget.balanceMinor).format()}'),
            TextField(
              controller: _amount,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Amount'),
            ),
            DropdownButtonFormField<String>(
              initialValue: _method,
              decoration: const InputDecoration(labelText: 'Payment method'),
              items: const [
                DropdownMenuItem(value: 'cash', child: Text('Cash')),
                DropdownMenuItem(value: 'card', child: Text('Card')),
                DropdownMenuItem(value: 'kbzpay', child: Text('KBZPay')),
                DropdownMenuItem(value: 'wavepay', child: Text('WavePay')),
                DropdownMenuItem(value: 'ayapay', child: Text('AYA Pay')),
                DropdownMenuItem(
                    value: 'mobile_wallet', child: Text('Other wallet')),
                DropdownMenuItem(
                    value: 'bank_transfer', child: Text('Bank transfer')),
              ],
              onChanged: (value) => setState(() => _method = value ?? 'cash'),
            ),
            TextField(
              controller: _reference,
              decoration:
                  const InputDecoration(labelText: 'Reference (optional)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(onPressed: _submit, child: const Text('Record payment')),
        ],
      );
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
