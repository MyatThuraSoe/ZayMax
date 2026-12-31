import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../core/widgets/charts/charts.dart';

class SupplierDetailPage extends ConsumerWidget {
  final String supplierId;

  const SupplierDetailPage({
    super.key,
    required this.supplierId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Supplier Detail'),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit),
            onPressed: () =>
                context.push('/purchases/suppliers/$supplierId/edit'),
            tooltip: 'Edit',
          ),
        ],
      ),
      body: ListView(
        children: [
          // Profile card
          _SupplierProfileCard(supplierId: supplierId),
          const SizedBox(height: AppSpacing.xl),
          // KPI row
          _SupplierKpiRow(supplierId: supplierId),
          const SizedBox(height: AppSpacing.xl),
          // 12-month spend chart
          _MonthlySpendChart(supplierId: supplierId),
          const SizedBox(height: AppSpacing.xl),
          // Top 10 products supplied
          _TopProductsSuppliedCard(supplierId: supplierId),
          const SizedBox(height: AppSpacing.xl),
          // Recent purchases
          _RecentPurchasesCard(supplierId: supplierId),
          const SizedBox(height: AppSpacing.xl),
          // Payment history
          _PaymentHistoryCard(supplierId: supplierId),
          const SizedBox(height: AppSpacing.xl),
        ],
      ),
    );
  }
}

class _SupplierProfileCard extends ConsumerWidget {
  final String supplierId;

  const _SupplierProfileCard({required this.supplierId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: ZxCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const CircleAvatar(
                  radius: 40,
                  child: Icon(Icons.business),
                ),
                const SizedBox(width: AppSpacing.lg),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Supplier Name',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'Supplier Company Ltd.',
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Phone',
                                  style: Theme.of(context).textTheme.labelSmall,
                                ),
                                const Text('+95 9 123 456 789'),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Email',
                                  style: Theme.of(context).textTheme.labelSmall,
                                ),
                                const Text('info@supplier.com'),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            Wrap(
              spacing: AppSpacing.md,
              children: [
                OutlinedButton.icon(
                  onPressed: () {},
                  icon: const Icon(Icons.edit),
                  label: const Text('Edit'),
                ),
                OutlinedButton.icon(
                  onPressed: () =>
                      context.go('/purchases/new?supplierId=$supplierId'),
                  icon: const Icon(Icons.shopping_cart),
                  label: const Text('New Purchase'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SupplierKpiRow extends ConsumerWidget {
  final String supplierId;

  const _SupplierKpiRow({required this.supplierId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Row(
        children: [
          Expanded(
            child: KpiCard(
              caption: 'Spent (All-time)',
              value: '125,000,000',
              unit: 'Ks',
              onTap: () {},
            ),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: KpiCard(
              caption: 'This Year',
              value: '45,000,000',
              unit: 'Ks',
              onTap: () {},
            ),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: KpiCard(
              caption: 'This Month',
              value: '8,500,000',
              unit: 'Ks',
              onTap: () {},
            ),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: KpiCard(
              caption: 'Outstanding',
              value: '2,100,000',
              unit: 'Ks',
              delta: const Chip(label: Text('Due')),
              onTap: () {},
            ),
          ),
        ],
      ),
    );
  }
}

class _MonthlySpendChart extends ConsumerWidget {
  final String supplierId;

  const _MonthlySpendChart({required this.supplierId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: AppBarChart(
        title: '12-Month Spending',
        data: List.generate(
          12,
          (i) => BarDataPoint(
            label: months[i],
            value: (5000000 + (i * 500000 * (i % 2 == 0 ? 1 : 0.8))).toDouble(),
          ),
        ),
        yAxisFormatter: (value) => Money(value.toInt()).format(),
      ),
    );
  }
}

class _TopProductsSuppliedCard extends ConsumerWidget {
  final String supplierId;

  const _TopProductsSuppliedCard({required this.supplierId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: ZxCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Top 10 Products Supplied',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                TextButton(
                  onPressed: () {},
                  child: const Text('View all'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: 10,
              itemBuilder: (context, index) {
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Text('${index + 1}'),
                  title: Text('Product ${index + 1}'),
                  subtitle: Text(
                    '${500 - index * 40} units · ${(500 - index * 40) * 50000} Ks',
                  ),
                  trailing: const Icon(Icons.arrow_outward, size: 20),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentPurchasesCard extends ConsumerWidget {
  final String supplierId;

  const _RecentPurchasesCard({required this.supplierId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: ZxCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Recent Purchases',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                TextButton(
                  onPressed: () {},
                  child: const Text('View all'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: 10,
              separatorBuilder: (_, __) => const Divider(),
              itemBuilder: (context, index) {
                final statuses = ['Pending', 'Received', 'Cancelled'];
                final status = statuses[index % statuses.length];
                final statusColors = {
                  'Pending': const Color(0xFFF57C00),
                  'Received': const Color(0xFF2E7D32),
                  'Cancelled': const Color(0xFFC62828),
                };

                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Purchase #PO-${1000 + index}'),
                  subtitle:
                      Text('${15000000 + index * 500000} Ks • 10 days ago'),
                  trailing: Chip(
                    label: Text(status),
                    backgroundColor: statusColors[status],
                    labelStyle: const TextStyle(color: Colors.white),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _PaymentHistoryCard extends ConsumerWidget {
  final String supplierId;

  const _PaymentHistoryCard({required this.supplierId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: ZxCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Payment History',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                TextButton(
                  onPressed: () {},
                  child: const Text('View all'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: 8,
              separatorBuilder: (_, __) => const Divider(),
              itemBuilder: (context, index) {
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                    child: Icon(Icons.payment),
                  ),
                  title: Text('Payment #${100 + index}'),
                  subtitle: Text(
                    '${5000000 + index * 500000} Ks • ${10 + index * 3} days ago',
                  ),
                  trailing: const Chip(
                    label: Text('Paid'),
                    backgroundColor: Colors.green,
                    labelStyle: TextStyle(color: Colors.white),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
