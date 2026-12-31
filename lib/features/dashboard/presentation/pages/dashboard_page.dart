import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/config/app_config.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../core/widgets/charts/charts.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../inventory/presentation/providers/inventory_providers.dart';
import '../../../maintenance/presentation/providers/maintenance_providers.dart';
import '../../../products/presentation/providers/product_providers.dart';
import '../../../products/presentation/widgets/expiry_chip.dart';
import '../../../reports/presentation/providers/report_providers.dart';
import '../../../products/domain/services/expiry_status.dart';
import '../../../../core/utils/money.dart';

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionControllerProvider);
    final canSell = session.can(ZxPermission.processSales.code);
    final canSeeSales = canSell || session.can(ZxPermission.viewReports.code);

    return Scaffold(
      body: ListView(
        children: [
          PageHeader(
            title: 'Dashboard',
            subtitle: AppConfig.tagline,
            action: canSell
                ? FilledButton.icon(
                    onPressed: () => context.go('/pos'),
                    icon: const Icon(Icons.point_of_sale_outlined),
                    label: const Text('Open POS'),
                  )
                : session.can(ZxPermission.createProducts.code)
                    ? FilledButton.icon(
                        onPressed: () => context.go('/products/new'),
                        icon: const Icon(Icons.add),
                        label: const Text('New product'),
                      )
                    : null,
          ),
          const SizedBox(height: AppSpacing.xl),
          if (canSeeSales) ...[
            // Setup checklist
            _SetupChecklistCard(),
            const SizedBox(height: AppSpacing.xl),
            // Period toggle
            _PeriodToggle(),
            const SizedBox(height: AppSpacing.xl),
            // Financial KPI row
            _FinancialKpiRow(),
            const SizedBox(height: AppSpacing.xl),
            // Stat cards
            _StatCardsRow(),
            const SizedBox(height: AppSpacing.xl),
            // Charts
            _ChartsRow(),
            const SizedBox(height: AppSpacing.xl),
            // Top products
            _TopProductsCard(),
            const SizedBox(height: AppSpacing.xl),
            // Recent activity
            _RecentActivityCard(),
            const SizedBox(height: AppSpacing.xl),
            // Low stock watchlist
            _LowStockWatchlistCard(),
            const SizedBox(height: AppSpacing.xl),
            // Expiring soon
            const _ExpiringSoonCard(),
            const SizedBox(height: AppSpacing.xl),
          ],
          if (session.can(ZxPermission.manageSettings.code)) ...[
            _BackupStatusCard(
              backup: ref.watch(lastAutomaticBackupProvider),
              onTap: () => context.go('/settings/maintenance'),
            ),
            const SizedBox(height: AppSpacing.xl),
          ],
          // Quick actions
          _QuickActionsRow(),
          const SizedBox(height: AppSpacing.xl),
          ZxCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Workspace',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.md),
                Text('Business: ${session.business?.name ?? '-'}'),
                Text('Branch: ${session.branch?.name ?? '-'}'),
                Text('Signed in as: ${session.user?.displayName ?? '-'}'),
                Text('Granted permissions: ${session.permissions.length}'),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
        ],
      ),
    );
  }
}

class _SetupChecklistCard extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ZxCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Setup Checklist',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              TextButton(
                onPressed: () {},
                child: const Text('Dismiss'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          LinearProgressIndicator(
            value: 0.66,
            minHeight: 8,
            backgroundColor: Theme.of(context).dividerColor,
            valueColor: AlwaysStoppedAnimation(
              Theme.of(context).colorScheme.primary,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            '2 of 3 steps completed',
            style: Theme.of(context).textTheme.labelSmall,
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.md,
            children: [
              _ChecklistItem(
                title: 'Configure shop info',
                completed: true,
                onTap: () => context.go('/settings'),
              ),
              _ChecklistItem(
                title: 'Add a category',
                completed: true,
                onTap: () => context.go('/products'),
              ),
              _ChecklistItem(
                title: 'Add a product',
                completed: false,
                onTap: () => context.go('/products/new'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ChecklistItem extends StatelessWidget {
  final String title;
  final bool completed;
  final VoidCallback onTap;

  const _ChecklistItem({
    required this.title,
    required this.completed,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Chip(
      avatar:
          Icon(completed ? Icons.check_circle : Icons.radio_button_unchecked),
      label: Text(title),
      onDeleted: !completed ? onTap : null,
    );
  }
}

class _PeriodToggle extends StatefulWidget {
  @override
  State<_PeriodToggle> createState() => _PeriodToggleState();
}

class _PeriodToggleState extends State<_PeriodToggle> {
  String selectedPeriod = 'today';

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: SegmentedButton<String>(
        segments: const <ButtonSegment<String>>[
          ButtonSegment<String>(
            value: 'today',
            label: Text('Today'),
          ),
          ButtonSegment<String>(
            value: 'week',
            label: Text('Week'),
          ),
          ButtonSegment<String>(
            value: 'month',
            label: Text('Month'),
          ),
        ],
        selected: <String>{selectedPeriod},
        onSelectionChanged: (Set<String> newSelection) {
          setState(() {
            selectedPeriod = newSelection.first;
          });
        },
      ),
    );
  }
}

class _FinancialKpiRow extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionControllerProvider);
    final canViewProfit = session.can(ZxPermission.viewProfitReports.code);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Row(
        children: [
          Expanded(
            child: KpiCard(
              caption: 'Revenue',
              value: '450,000',
              unit: 'Ks',
              onTap: () => context.go('/reports'),
            ),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: KpiCard(
              caption: 'Gross Profit',
              value: canViewProfit ? '120,000' : '—',
              unit: 'Ks',
              onTap: canViewProfit ? () => context.go('/reports') : null,
            ),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: KpiCard(
              caption: 'Expenses',
              value: '45,000',
              unit: 'Ks',
              onTap: () => context.go('/accounting'),
            ),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: KpiCard(
              caption: 'Net Profit',
              value: canViewProfit ? '75,000' : '—',
              unit: 'Ks',
              isHighlighted: true,
              onTap: canViewProfit ? () => context.go('/reports') : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCardsRow extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final products = ref.watch(productListProvider).value ?? const [];
    final lowStockCount = ref.watch(lowStockCountProvider);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Row(
        children: [
          Expanded(
            child: KpiCard(
              caption: 'Sales today',
              value: '24',
              onTap: () => context.go('/sales'),
            ),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: KpiCard(
              caption: 'Products in stock',
              value: '${products.length}',
              onTap: () => context.go('/products'),
            ),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: KpiCard(
              caption: 'Low stock alerts',
              value: '$lowStockCount',
              delta: lowStockCount > 0
                  ? Chip(
                      label: const Text('Warning'),
                      backgroundColor:
                          Theme.of(context).colorScheme.errorContainer,
                      labelStyle: TextStyle(
                        color: Theme.of(context).colorScheme.onErrorContainer,
                      ),
                    )
                  : null,
              onTap: lowStockCount > 0 ? () => context.go('/inventory') : null,
            ),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: KpiCard(
              caption: 'Active shift',
              value: '—',
              delta: const Chip(label: Text('No shift open')),
              onTap: () => context.go('/shift'),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChartsRow extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return const Column(
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: Row(
            children: [
              Expanded(
                child: AppTrendChart(
                  title: '7-day Revenue',
                  data: [],
                  isLoading: false,
                ),
              ),
              SizedBox(width: AppSpacing.lg),
              Expanded(
                child: AppBarChart(
                  title: '14-day Stock Movement',
                  data: [],
                  isLoading: false,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TopProductsCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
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
                  'Top 5 Products',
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
              itemCount: 5,
              itemBuilder: (context, index) {
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Product ${index + 1}'),
                  subtitle: Text('${100 - index * 20} sales · 1,500,000 Ks'),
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

class _RecentActivityCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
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
                  'Recent Activity',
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
                  leading: const CircleAvatar(
                    child: Icon(Icons.receipt_long_outlined),
                  ),
                  title: Text('Receipt #RCP-${1000 + index}'),
                  subtitle: Text('45,000 Ks · Today at 10:${30 + index}am'),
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

class _LowStockWatchlistCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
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
                  'Low Stock Watchlist',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                TextButton(
                  onPressed: () {},
                  child: const Text('Manage'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: 3,
              itemBuilder: (context, index) {
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Product name ${index + 1}'),
                  subtitle: Text('Only ${5 - index} items left'),
                  trailing: Chip(
                    label: const Text('LOW'),
                    backgroundColor:
                        Theme.of(context).colorScheme.errorContainer,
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

class _ExpiringSoonCard extends ConsumerWidget {
  const _ExpiringSoonCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionControllerProvider);
    if (!session.can(ZxPermission.viewInventory.code)) {
      return const SizedBox.shrink();
    }
    final rows = ref.watch(expiringStockReportProvider(30));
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
                  'Expiring soon',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                TextButton(
                  onPressed: () => context.go('/reports/expiring-stock'),
                  child: const Text('View all'),
                ),
              ],
            ),
            rows.when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                child: LinearProgressIndicator(),
              ),
              error: (error, _) => Text(
                'Could not load expiring stock: $error',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              data: (items) {
                if (items.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
                    child: Text('Nothing expires in the next 30 days.'),
                  );
                }
                final totalValue = items.fold<int>(
                  0,
                  (sum, item) => sum + item.stockValueMinor,
                );
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${items.length} item(s) expiring within 30 days • '
                      '${Money(totalValue).format()} at risk',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    for (final item in items.take(5))
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(item.displayName),
                        subtitle: Text(
                          '${item.quantityOnHand} on hand • '
                          '${item.expiryDate.year}-'
                          '${item.expiryDate.month.toString().padLeft(2, '0')}-'
                          '${item.expiryDate.day.toString().padLeft(2, '0')}',
                        ),
                        trailing: ExpiryStatusChip(
                          status: ExpiryRules.statusFor(item.expiryDate),
                          expiryDate: item.expiryDate,
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickActionsRow extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionControllerProvider);
    final canSell = session.can(ZxPermission.processSales.code);
    final canCreateProduct = session.can(ZxPermission.createProducts.code);
    final canCreateCustomer = session.can(ZxPermission.manageCustomers.code);
    final canCreatePurchase = session.can(ZxPermission.managePurchases.code);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Row(
        children: [
          if (canSell)
            Expanded(
              child: FilledButton.icon(
                onPressed: () => context.go('/pos'),
                icon: const Icon(Icons.point_of_sale_outlined),
                label: const Text('New Sale'),
              ),
            ),
          if (canSell) const SizedBox(width: AppSpacing.lg),
          if (canCreateProduct)
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => context.go('/products/new'),
                icon: const Icon(Icons.inventory_2_outlined),
                label: const Text('Product'),
              ),
            ),
          if (canCreateProduct) const SizedBox(width: AppSpacing.lg),
          if (canCreateCustomer)
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => context.go('/customers/new'),
                icon: const Icon(Icons.person_add_outlined),
                label: const Text('Customer'),
              ),
            ),
          if (canCreateCustomer) const SizedBox(width: AppSpacing.lg),
          if (canCreatePurchase)
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => context.go('/purchases/new'),
                icon: const Icon(Icons.shopping_cart_outlined),
                label: const Text('Purchase'),
              ),
            ),
        ],
      ),
    );
  }
}

class _BackupStatusCard extends StatelessWidget {
  const _BackupStatusCard({required this.backup, required this.onTap});

  final AsyncValue<DateTime?> backup;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        child: ZxCard(
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.backup_outlined),
            title: const Text('Automatic database backup'),
            subtitle: backup.when(
              loading: () => const Text('Checking backup status...'),
              error: (error, _) => Text('Backup status unavailable: $error'),
              data: (date) {
                if (date == null ||
                    DateTime.now().difference(date) >=
                        const Duration(days: 1)) {
                  return const Text(
                    'Warning: no recent automatic backup is available.',
                  );
                }
                return Text('Last backup: ${date.toLocal()}');
              },
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: onTap,
          ),
        ),
      );
}
