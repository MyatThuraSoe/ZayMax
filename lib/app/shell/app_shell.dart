import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../core/permissions/permissions.dart';
import '../../features/authentication/presentation/providers/auth_providers.dart';
import '../theme/app_theme.dart';

class AppShell extends ConsumerStatefulWidget {
  const AppShell({
    required this.currentLocation,
    required this.child,
    super.key,
  });

  final String currentLocation;
  final Widget child;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  bool _showMenuLabels = true;

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionControllerProvider);
    final wide =
        MediaQuery.sizeOf(context).width >= AppConstants.desktopBreakpoint;
    final items = <_NavDestination>[
      const _NavDestination(
        '/dashboard',
        'Dashboard',
        Icons.dashboard_outlined,
      ),
      if (session.can(ZxPermission.processSales.code))
        const _NavDestination('/pos', 'POS', Icons.point_of_sale_outlined),
      if (session.can(ZxPermission.processSales.code) ||
          session.can(ZxPermission.viewReports.code) ||
          session.can(ZxPermission.refundTransactions.code))
        const _NavDestination(
          '/sales',
          'Sales',
          Icons.receipt_long_outlined,
        ),
      if (session.can(ZxPermission.manageOrders.code))
        const _NavDestination(
          '/orders',
          'Orders',
          Icons.shopping_bag_outlined,
        ),
      if (session.can(ZxPermission.manageDeliveries.code))
        const _NavDestination(
          '/deliveries',
          'Deliveries',
          Icons.delivery_dining_outlined,
        ),
      if (session.can(ZxPermission.viewCustomers.code))
        const _NavDestination(
          '/customers',
          'Customers',
          Icons.people_outline,
        ),
      if (session.can(ZxPermission.managePurchases.code))
        const _NavDestination(
          '/purchases',
          'Purchases',
          Icons.local_shipping_outlined,
        ),
      if (session.can(ZxPermission.viewProducts.code))
        const _NavDestination(
          '/products',
          'Products',
          Icons.inventory_2_outlined,
        ),
      if (session.can(ZxPermission.viewInventory.code))
        const _NavDestination(
          '/inventory',
          'Inventory',
          Icons.warehouse_outlined,
        ),
      if (session.can(ZxPermission.manageExpenses.code))
        const _NavDestination(
          '/expenses',
          'Expenses',
          Icons.payments_outlined,
        ),
      if (session.can(ZxPermission.viewReports.code) ||
          session.can(ZxPermission.viewAccounting.code))
        const _NavDestination(
          '/reports',
          'Reports',
          Icons.bar_chart_outlined,
        ),
      if (session.can(ZxPermission.viewAccounting.code))
        const _NavDestination(
          '/accounting',
          'Accounting',
          Icons.account_balance_outlined,
        ),
      if (session.can(ZxPermission.manageBranches.code))
        const _NavDestination(
          '/settings/branches',
          'Branches',
          Icons.store_mall_directory_outlined,
        ),
      if (session.can(ZxPermission.manageSettings.code))
        const _NavDestination(
          '/settings/shop-info',
          'Shop info',
          Icons.storefront_outlined,
        ),
      if (session.can(ZxPermission.manageBranches.code))
        const _NavDestination(
          '/settings/maintenance',
          'Maintenance',
          Icons.settings_outlined,
        ),
      const _NavDestination(
        '/settings/app-info',
        'App info',
        Icons.info_outline,
      ),
    ];
    final selected = items.indexWhere(
      (item) =>
          widget.currentLocation == item.route ||
          widget.currentLocation.startsWith('${item.route}/'),
    );
    final navigation = SizedBox(
      width: _showMenuLabels ? 240 : 76,
      child: Material(
        color: Theme.of(context).colorScheme.surface,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
                  for (var index = 0; index < items.length; index++)
                    Tooltip(
                      message: items[index].label,
                      child: ListTile(
                        selected: index == selected,
                        leading: Icon(items[index].icon),
                        title: _showMenuLabels ? Text(items[index].label) : null,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: _showMenuLabels ? 16 : 24,
                        ),
                        minLeadingWidth: 24,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        onTap: () => context.go(items[index].route),
                      ),
                    ),
                ],
              ),
            ),
            const Divider(height: 1),
            Tooltip(
              message:
                  _showMenuLabels ? 'Hide menu labels' : 'Show menu labels',
              child: ListTile(
                leading: Icon(
                  _showMenuLabels ? Icons.chevron_left : Icons.chevron_right,
                ),
                title: _showMenuLabels ? const Text('Hide labels') : null,
                contentPadding: EdgeInsets.symmetric(
                  horizontal: _showMenuLabels ? 16 : 24,
                ),
                minLeadingWidth: 24,
                onTap: () =>
                    setState(() => _showMenuLabels = !_showMenuLabels),
              ),
            ),
          ],
        ),
      ),
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(session.business?.name ?? 'ZayMax'),
        actions: [
          if (session.allowedBranches.length > 1)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: session.branch?.id,
                  items: [
                    for (final branch in session.allowedBranches)
                      DropdownMenuItem(
                        value: branch.id,
                        child: Text(branch.name),
                      ),
                  ],
                  onChanged: (branchId) {
                    if (branchId != null) {
                      ref
                          .read(sessionControllerProvider.notifier)
                          .selectBranch(branchId);
                    }
                  },
                ),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Center(
                child: Text(
                  '${session.user?.displayName ?? ''} · '
                  '${session.branch?.name ?? 'No branch'}',
                ),
              ),
            ),
          IconButton(
            tooltip: 'Switch business',
            onPressed:
                ref.read(sessionControllerProvider.notifier).switchBusiness,
            icon: const Icon(Icons.swap_horiz),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Row(
        children: [
          if (wide) navigation,
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: widget.child,
            ),
          ),
        ],
      ),
      drawer: wide ? null : Drawer(child: navigation),
    );
  }
}

class _NavDestination {
  const _NavDestination(this.route, this.label, this.icon);
  final String route;
  final String label;
  final IconData icon;
}
