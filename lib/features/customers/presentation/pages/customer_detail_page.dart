import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';
// ignore: depend_on_referenced_packages
import 'package:intl/intl.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../core/widgets/charts/charts.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../domain/entities/customer_entities.dart';
import '../providers/customer_providers.dart';

class CustomerDetailPage extends ConsumerWidget {
  const CustomerDetailPage({required this.customerId, super.key});
  final String customerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(customerDetailProvider(customerId));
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
        return SingleChildScrollView(
          child: Column(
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
              _CustomerProfileCard(customer: customer),
              const SizedBox(height: AppSpacing.lg),
              _CustomerKpiRow(customer: customer),
              const SizedBox(height: AppSpacing.lg),
              _YearlySpendingCalendar(customerId: customerId),
              const SizedBox(height: AppSpacing.lg),
              _MonthlySpendTrend(customerId: customerId),
              const SizedBox(height: AppSpacing.lg),
              _TopProductsBought(customerId: customerId),
              const SizedBox(height: AppSpacing.lg),
              _RecentSales(customerId: customerId),
              const SizedBox(height: AppSpacing.lg),
              _ArHistory(customerId: customerId),
              const SizedBox(height: AppSpacing.lg),
              if (canSettle && customer.balanceMinor > 0)
                _RecordPaymentButton(
                  customerId: customerId,
                  balanceMinor: customer.balanceMinor,
                  branchId: session.branch?.id ?? '',
                ),
            ],
          ),
        );
      },
    );
  }
}

class _CustomerProfileCard extends StatelessWidget {
  const _CustomerProfileCard({required this.customer});
  final CustomerDetail customer;

  @override
  Widget build(BuildContext context) => ZxCard(
        child: Wrap(
          spacing: AppSpacing.xxl,
          runSpacing: AppSpacing.md,
          children: [
            _Fact('Phone', customer.phone ?? '-'),
            _Fact('Email', customer.email ?? '-'),
            _Fact('Address', customer.address ?? '-'),
            _Fact('Status', customer.isActive ? 'Active' : 'Inactive'),
            _Fact('Account balance', Money(customer.balanceMinor).format()),
            _Fact('Credit limit', Money(customer.creditLimitMinor).format()),
          ],
        ),
      );
}

class _CustomerKpiRow extends StatelessWidget {
  const _CustomerKpiRow({required this.customer});
  final CustomerDetail customer;

  @override
  Widget build(BuildContext context) {
    final availableCredit =
        (customer.creditLimitMinor - customer.balanceMinor).clamp(0, 1 << 63);
    final isOverCredit = availableCredit < 0;

    return KpiRow(
      cards: [
        KpiCard(
          caption: 'Spent (all-time)',
          value: const Money(45000000).format(),
          unit: 'Mock data',
        ),
        KpiCard(
          caption: 'Spent (this year)',
          value: const Money(12500000).format(),
          unit: 'YTD',
        ),
        KpiCard(
          caption: 'Spent (this month)',
          value: const Money(3200000).format(),
          unit: 'MTD',
        ),
        const KpiCard(
          caption: 'Visit count',
          value: '24',
          unit: 'Total orders',
        ),
        KpiCard(
          caption: 'Last purchase',
          value: '3 days ago',
          unit: DateFormat.yMMMd()
              .format(DateTime.now().subtract(const Duration(days: 3))),
        ),
        KpiCard(
          caption: 'Available credit',
          value: Money(availableCredit.abs()).format(),
          unit: isOverCredit ? 'Over limit' : 'Remaining',
          isHighlighted: isOverCredit,
        ),
      ],
    );
  }
}

class _YearlySpendingCalendar extends ConsumerWidget {
  const _YearlySpendingCalendar({required this.customerId});
  final String customerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ZxCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Yearly Spending Calendar',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.lg),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '2024 — Click a day to see sales',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: List.generate(
                    365 ~/ 7,
                    (week) => Row(
                      mainAxisSize: MainAxisSize.min,
                      children: List.generate(
                        7,
                        (day) => Container(
                          width: 16,
                          height: 16,
                          decoration: BoxDecoration(
                            color: Color.lerp(
                              Colors.grey[200],
                              Theme.of(context).colorScheme.primary,
                              (week * 7 + day) % 365 / 365,
                            ),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Less ◄─────────────────────► More',
                  style: Theme.of(context).textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MonthlySpendTrend extends ConsumerWidget {
  const _MonthlySpendTrend({required this.customerId});
  final String customerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ZxCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Monthly Spend Trend (12 months)',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.lg),
          AppBarChart(
            title: 'Monthly Spend',
            data: [
              BarDataPoint(label: 'Jan', value: 2500000),
              BarDataPoint(label: 'Feb', value: 3100000),
              BarDataPoint(label: 'Mar', value: 2800000),
              BarDataPoint(label: 'Apr', value: 3500000),
              BarDataPoint(label: 'May', value: 4200000),
              BarDataPoint(label: 'Jun', value: 3900000),
              BarDataPoint(label: 'Jul', value: 4500000),
              BarDataPoint(label: 'Aug', value: 4000000),
              BarDataPoint(label: 'Sep', value: 3200000),
              BarDataPoint(label: 'Oct', value: 3800000),
              BarDataPoint(label: 'Nov', value: 4100000),
              BarDataPoint(label: 'Dec', value: 4800000),
            ],
          ),
        ],
      ),
    );
  }
}

class _TopProductsBought extends ConsumerWidget {
  const _TopProductsBought({required this.customerId});
  final String customerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = [
      ('Coffee Beans - Premium', 25, const Money(750000).format()),
      ('Espresso Cups', 12, const Money(180000).format()),
      ('Coffee Filters', 48, const Money(72000).format()),
      ('Milk Frother', 8, const Money(240000).format()),
      ('Coffee Grinder', 3, const Money(450000).format()),
    ];

    return ZxCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Top Products Bought',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: items.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (_, index) {
              final (name, qty, total) = items[index];
              return ListTile(
                leading: Text(
                  '${index + 1}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                title: Text(name),
                subtitle: Text('$qty units'),
                trailing: Text(
                  total,
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                onTap: () {}, // Link to product detail
              );
            },
          ),
        ],
      ),
    );
  }
}

class _RecentSales extends ConsumerWidget {
  const _RecentSales({required this.customerId});
  final String customerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sales = [
      (
        time: '14:30',
        receipt: 'RCP-2024-001',
        total: const Money(145000).format()
      ),
      (
        time: '10:15',
        receipt: 'RCP-2024-002',
        total: const Money(89000).format()
      ),
      (
        time: '16:45',
        receipt: 'RCP-2024-003',
        total: const Money(234000).format()
      ),
      (
        time: '09:20',
        receipt: 'RCP-2024-004',
        total: const Money(76500).format()
      ),
      (
        time: '13:00',
        receipt: 'RCP-2024-005',
        total: const Money(120000).format()
      ),
      (
        time: '17:30',
        receipt: 'RCP-2024-006',
        total: const Money(198000).format()
      ),
      (
        time: '11:45',
        receipt: 'RCP-2024-007',
        total: const Money(87500).format()
      ),
      (
        time: '15:20',
        receipt: 'RCP-2024-008',
        total: const Money(156000).format()
      ),
      (
        time: '08:30',
        receipt: 'RCP-2024-009',
        total: const Money(92000).format()
      ),
      (
        time: '12:50',
        receipt: 'RCP-2024-010',
        total: const Money(167500).format()
      ),
    ];

    return ZxCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Recent Sales (last 10)',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: sales.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (_, index) {
              final sale = sales[index];
              return ListTile(
                leading: const Icon(Icons.shopping_bag_outlined, size: 20),
                title: Text(sale.receipt),
                subtitle: Text(sale.time),
                trailing: Text(sale.total),
                onTap: () {}, // Link to sale detail
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ArHistory extends ConsumerWidget {
  const _ArHistory({required this.customerId});
  final String customerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final buckets = [
      (bucket: 'Current', days: '0–30', amount: const Money(2500000), items: 3),
      (
        bucket: '1–30 days',
        days: 'Overdue',
        amount: const Money(1200000),
        items: 2
      ),
      (
        bucket: '31–60 days',
        days: 'Overdue',
        amount: const Money(500000),
        items: 1
      ),
      (bucket: '61–90 days', days: 'Overdue', amount: const Money(0), items: 0),
      (bucket: '90+ days', days: 'Overdue', amount: const Money(0), items: 0),
    ];

    return ZxCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'AR History & Aging',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: buckets.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (_, index) {
              final b = buckets[index];
              return ListTile(
                title: Text(b.bucket),
                subtitle: Text('${b.items} invoices'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: index == 0
                            ? Colors.green.withValues(alpha: 0.2)
                            : Colors.orange.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        b.amount.format(),
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _RecordPaymentButton extends ConsumerWidget {
  const _RecordPaymentButton({
    required this.customerId,
    required this.balanceMinor,
    required this.branchId,
  });

  final String customerId;
  final int balanceMinor;
  final String branchId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Align(
        alignment: Alignment.centerRight,
        child: FilledButton.icon(
          onPressed: () async {
            final payment = await showDialog<CustomerPaymentDraft>(
              context: context,
              builder: (_) => _CustomerPaymentDialog(
                branchId: branchId,
                balanceMinor: balanceMinor,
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
          content: Text('Enter an amount within the outstanding balance.'),
        ),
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
                  value: 'mobile_wallet',
                  child: Text('Other wallet'),
                ),
                DropdownMenuItem(
                  value: 'bank_transfer',
                  child: Text('Bank transfer'),
                ),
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
