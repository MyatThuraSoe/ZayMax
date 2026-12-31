import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/permissions/permissions.dart';
import '../../features/authentication/presentation/pages/auth_pages.dart';
import '../../features/authentication/presentation/providers/auth_providers.dart';
import '../../features/accounting/presentation/pages/accounting_page.dart';
import '../../features/branches/presentation/pages/branches_page.dart';
import '../../features/customers/presentation/pages/customer_detail_page.dart';
import '../../features/customers/presentation/pages/customer_editor_page.dart';
import '../../features/customers/presentation/pages/customers_page.dart';
import '../../features/dashboard/presentation/pages/dashboard_page.dart';
import '../../features/delivery/presentation/pages/create_delivery_page.dart';
import '../../features/delivery/presentation/pages/deliveries_page.dart';
import '../../features/delivery/presentation/pages/delivery_detail_page.dart';
import '../../features/expenses/presentation/pages/expenses_page.dart';
import '../../features/inventory/presentation/pages/inventory_page.dart';
import '../../features/inventory/presentation/pages/stock_adjustment_page.dart';
import '../../features/inventory/presentation/pages/stock_movements_page.dart';
import '../../features/inventory/presentation/pages/stock_transfer_page.dart';
import '../../features/maintenance/presentation/pages/maintenance_page.dart';
import '../../features/orders/presentation/pages/create_order_page.dart';
import '../../features/orders/presentation/pages/order_detail_page.dart';
import '../../features/orders/presentation/pages/orders_page.dart';
import '../../features/products/presentation/pages/lookups_page.dart';
import '../../features/products/presentation/pages/product_detail_page.dart';
import '../../features/products/presentation/pages/product_editor_page.dart';
import '../../features/products/presentation/pages/products_page.dart';
import '../../features/purchases/presentation/pages/create_purchase_page.dart';
import '../../features/purchases/presentation/pages/purchase_detail_page.dart';
import '../../features/purchases/presentation/pages/purchases_page.dart';
import '../../features/purchases/presentation/pages/supplier_detail_page.dart';
import '../../features/purchases/presentation/pages/supplier_return_page.dart';
import '../../features/purchases/presentation/pages/suppliers_page.dart';
import '../../features/reports/presentation/pages/reports_page.dart';
import '../../features/reports/presentation/pages/report_cashier_performance_page.dart';
import '../../features/reports/presentation/pages/report_dead_stock_page.dart';
import '../../features/reports/presentation/pages/report_customer_ltv_page.dart';
import '../../features/reports/presentation/pages/report_customer_retention_page.dart';
import '../../features/reports/presentation/pages/report_sales_timing_heatmap_page.dart';
import '../../features/reports/presentation/pages/report_employee_shifts_page.dart';
import '../../features/reports/presentation/pages/report_drawer_sessions_page.dart';
import '../../features/reports/presentation/pages/report_end_of_day_page.dart';
import '../../features/reports/presentation/pages/report_payables_aging_page.dart';
import '../../features/reports/presentation/pages/report_receivables_aging_page.dart';
import '../../features/reports/presentation/pages/report_category_comparison_page.dart';
import '../../features/reports/presentation/pages/report_profit_by_supplier_page.dart';
import '../../features/reports/presentation/pages/report_expiring_stock_page.dart';
import '../../features/promotions/presentation/pages/promotions_page.dart';
import '../../features/pricing/presentation/pages/price_lists_page.dart';
import '../../features/stock_counts/presentation/pages/stock_count_detail_page.dart';
import '../../features/stock_counts/presentation/pages/stock_counts_page.dart';
import '../../features/settings/presentation/pages/app_info_page.dart';
import '../../features/settings/presentation/pages/audit_log_page.dart';
import '../../features/settings/presentation/pages/shop_info_page.dart';
import '../../features/settings/presentation/pages/system_settings_page.dart';
import '../../features/shifts/presentation/pages/cash_shift_page.dart';
import '../../features/returns/presentation/pages/sale_return_page.dart';
import '../../features/sales/presentation/pages/pos_page.dart';
import '../../features/sales/presentation/pages/sales_history_page.dart';
import '../../l10n/app_localizations.dart';
import '../shell/app_shell.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final refresh = _RouterRefresh();
  ref.onDispose(refresh.dispose);
  ref.listen(sessionControllerProvider, (_, __) => refresh.notify());

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) {
      final session = ref.read(sessionControllerProvider);
      final location = state.matchedLocation;
      switch (session.status) {
        case SessionStatus.loading:
          return location == '/splash' ? null : '/splash';
        case SessionStatus.ownerSetupRequired:
          return location == '/setup' ? null : '/setup';
        case SessionStatus.unauthenticated:
          return location == '/login' ? null : '/login';
        case SessionStatus.businessSelectionRequired:
          return location == '/businesses' ? null : '/businesses';
        case SessionStatus.authenticated:
          const authLocations = {'/splash', '/setup', '/login', '/businesses'};
          if (authLocations.contains(location)) return '/dashboard';

          if (location.startsWith('/inventory')) {
            final mutation = location == '/inventory/adjust' ||
                location == '/inventory/transfer';
            if (!session.can(ZxPermission.viewInventory.code) ||
                (mutation && !session.can(ZxPermission.manageInventory.code))) {
              return '/access-denied';
            }
          }
          if (location.startsWith('/purchases') &&
              !session.can(ZxPermission.managePurchases.code)) {
            return '/access-denied';
          }
          if (location.startsWith('/pos') &&
              !session.can(ZxPermission.processSales.code)) {
            return '/access-denied';
          }
          if (location.startsWith('/sales/') &&
              location.endsWith('/return') &&
              !session.can(ZxPermission.refundTransactions.code)) {
            return '/access-denied';
          }
          if (location.startsWith('/sales') &&
              !session.can(ZxPermission.processSales.code) &&
              !session.can(ZxPermission.viewReports.code) &&
              !session.can(ZxPermission.refundTransactions.code)) {
            return '/access-denied';
          }
          if (location.startsWith('/customers')) {
            final mutation =
                location == '/customers/new' || location.endsWith('/edit');
            if (!session.can(ZxPermission.viewCustomers.code) ||
                (mutation && !session.can(ZxPermission.manageCustomers.code))) {
              return '/access-denied';
            }
          }
          if (location.startsWith('/orders') &&
              !session.can(ZxPermission.manageOrders.code)) {
            return '/access-denied';
          }
          if (location.startsWith('/deliveries') &&
              !session.can(ZxPermission.manageDeliveries.code)) {
            return '/access-denied';
          }
          if (location == '/reports/expiring-stock' &&
              !session.can(ZxPermission.viewInventory.code) &&
              !session.can(ZxPermission.viewReports.code) &&
              !session.can(ZxPermission.viewAccounting.code)) {
            return '/access-denied';
          }
          if (location.startsWith('/reports') &&
              location != '/reports/expiring-stock' &&
              !session.can(ZxPermission.viewReports.code) &&
              !session.can(ZxPermission.viewAccounting.code)) {
            return '/access-denied';
          }
          if (location.startsWith('/promotions') &&
              !session.can(ZxPermission.managePromotions.code)) {
            return '/access-denied';
          }
          if (location.startsWith('/price-lists') &&
              !session.can(ZxPermission.managePriceLists.code)) {
            return '/access-denied';
          }
          if (location.startsWith('/stock-counts') &&
              !session.can(ZxPermission.manageStockCounts.code)) {
            return '/access-denied';
          }
          if (location.startsWith('/accounting') &&
              !session.can(ZxPermission.viewAccounting.code)) {
            return '/access-denied';
          }
          if (location.startsWith('/expenses') &&
              !session.can(ZxPermission.manageExpenses.code)) {
            return '/access-denied';
          }
          if (location.startsWith('/products')) {
            if (!session.can(ZxPermission.viewProducts.code)) {
              return '/access-denied';
            }
            if (location == '/products/new' &&
                !session.can(ZxPermission.createProducts.code)) {
              return '/access-denied';
            }
            if (location != '/products' &&
                location != '/products/new' &&
                location != '/products/lookups' &&
                !session.can(ZxPermission.editProducts.code)) {
              return '/access-denied';
            }
          }
          if (location == '/shift' &&
              !session.can(ZxPermission.processSales.code) &&
              !session.can(ZxPermission.manageShifts.code)) {
            return '/access-denied';
          }
          if ((location == '/settings' ||
                  location.startsWith('/settings/system')) &&
              !session.can(ZxPermission.manageSettings.code)) {
            return '/access-denied';
          }
          if (location.startsWith('/settings/audit-logs') &&
              !session.can(ZxPermission.viewAuditLogs.code)) {
            return '/access-denied';
          }
          if (location.startsWith('/settings/branches') &&
              !session.can(ZxPermission.manageBranches.code)) {
            return '/access-denied';
          }
          if (location.startsWith('/settings/maintenance') &&
              !session.can(ZxPermission.manageSettings.code)) {
            return '/access-denied';
          }
          if (location.startsWith('/settings/shop-info') &&
              !session.can(ZxPermission.manageSettings.code)) {
            return '/access-denied';
          }
          return null;
      }
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, __) => const SplashPage()),
      GoRoute(path: '/setup', builder: (_, __) => const OwnerSetupPage()),
      GoRoute(path: '/login', builder: (_, __) => const LoginPage()),
      GoRoute(
        path: '/businesses',
        builder: (_, __) => const BusinessSelectionPage(),
      ),
      ShellRoute(
        builder: (context, state, child) => AppShell(
          currentLocation: state.uri.path,
          child: child,
        ),
        routes: [
          GoRoute(
            path: '/access-denied',
            builder: (_, __) => const _AccessDeniedPage(),
          ),
          GoRoute(
            path: '/dashboard',
            builder: (_, __) => const DashboardPage(),
          ),
          GoRoute(path: '/pos', builder: (_, __) => const PosPage()),
          GoRoute(
            path: '/sales',
            builder: (_, __) => const SalesHistoryPage(),
            routes: [
              GoRoute(
                path: ':saleId',
                builder: (_, state) => SaleReceiptPage(
                  saleId: state.pathParameters['saleId']!,
                ),
                routes: [
                  GoRoute(
                    path: 'return',
                    builder: (_, state) => SaleReturnPage(
                      saleId: state.pathParameters['saleId']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: '/orders',
            builder: (_, __) => const OrdersPage(),
            routes: [
              GoRoute(
                path: 'new',
                builder: (_, __) => const CreateOrderPage(),
              ),
              GoRoute(
                path: ':orderId',
                builder: (_, state) => OrderDetailPage(
                  orderId: state.pathParameters['orderId']!,
                ),
              ),
            ],
          ),
          GoRoute(
            path: '/deliveries',
            builder: (_, __) => const DeliveriesPage(),
            routes: [
              GoRoute(
                path: 'new',
                redirect: (_, state) =>
                    state.uri.queryParameters['orderId'] == null
                        ? '/deliveries'
                        : null,
                builder: (_, state) => CreateDeliveryPage(
                  orderId: state.uri.queryParameters['orderId']!,
                ),
              ),
              GoRoute(
                path: ':deliveryId',
                builder: (_, state) => DeliveryDetailPage(
                  deliveryId: state.pathParameters['deliveryId']!,
                ),
              ),
            ],
          ),
          GoRoute(
            path: '/customers',
            builder: (_, __) => const CustomersPage(),
            routes: [
              GoRoute(
                path: 'new',
                builder: (_, __) => const CustomerEditorPage(),
              ),
              GoRoute(
                path: ':customerId',
                builder: (_, state) => CustomerDetailPage(
                  customerId: state.pathParameters['customerId']!,
                ),
                routes: [
                  GoRoute(
                    path: 'edit',
                    builder: (_, state) => CustomerEditorPage(
                      customerId: state.pathParameters['customerId'],
                    ),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: '/purchases',
            builder: (_, __) => const PurchasesPage(),
            routes: [
              GoRoute(
                path: 'new',
                builder: (_, __) => const CreatePurchasePage(),
              ),
              GoRoute(
                path: 'suppliers',
                builder: (_, __) => const SuppliersPage(),
                routes: [
                  GoRoute(
                    path: ':supplierId',
                    builder: (_, state) => SupplierDetailPage(
                      supplierId: state.pathParameters['supplierId']!,
                    ),
                    routes: [
                      GoRoute(
                        path: 'edit',
                        builder: (_, state) => const CreatePurchasePage(),
                      ),
                    ],
                  ),
                ],
              ),
              GoRoute(
                path: ':purchaseId',
                builder: (_, state) => PurchaseDetailPage(
                  purchaseId: state.pathParameters['purchaseId']!,
                ),
                routes: [
                  GoRoute(
                    path: 'return',
                    builder: (_, state) => SupplierReturnPage(
                      purchaseId: state.pathParameters['purchaseId']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: '/products',
            builder: (_, __) => const ProductsPage(),
            routes: [
              GoRoute(
                path: 'new',
                builder: (_, __) => const ProductEditorPage(),
              ),
              GoRoute(
                path: 'lookups',
                builder: (_, __) => const LookupsPage(),
              ),
              GoRoute(
                path: ':variantId',
                builder: (_, state) => ProductDetailPage(
                  variantId: state.pathParameters['variantId']!,
                ),
                routes: [
                  GoRoute(
                    path: 'edit',
                    builder: (_, state) => ProductEditorPage(
                      productId: state.pathParameters['variantId'],
                    ),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: '/inventory',
            builder: (_, __) => const InventoryPage(),
            routes: [
              GoRoute(
                path: 'movements',
                builder: (_, __) => const StockMovementsPage(),
              ),
              GoRoute(
                path: 'adjust',
                builder: (_, state) => StockAdjustmentPage(
                  initialVariantId: state.uri.queryParameters['variantId'],
                ),
              ),
              GoRoute(
                path: 'transfer',
                builder: (_, __) => const StockTransferPage(),
              ),
            ],
          ),
          GoRoute(
            path: '/reports',
            builder: (_, __) => const ReportsPage(),
            routes: [
              GoRoute(
                path: 'cashier-performance',
                builder: (_, __) => const CashierPerformanceReportPage(),
              ),
              GoRoute(
                path: 'dead-stock',
                builder: (_, __) => const DeadStockReportPage(),
              ),
              GoRoute(
                path: 'customer-ltv',
                builder: (_, __) => const CustomerLtvReportPage(),
              ),
              GoRoute(
                path: 'customer-retention',
                builder: (_, __) => const CustomerRetentionReportPage(),
              ),
              GoRoute(
                path: 'sales-timing-heatmap',
                builder: (_, __) => const SalesTimingHeatmapReportPage(),
              ),
              GoRoute(
                path: 'employee-shifts',
                builder: (_, __) => const EmployeeShiftsReportPage(),
              ),
              GoRoute(
                path: 'drawer-sessions',
                builder: (_, __) => const DrawerSessionsReportPage(),
              ),
              GoRoute(
                path: 'end-of-day',
                builder: (_, __) => const EndOfDayReportPage(),
              ),
              GoRoute(
                path: 'payables-aging',
                builder: (_, __) => const PayablesAgingReportPage(),
              ),
              GoRoute(
                path: 'receivables-aging',
                builder: (_, __) => const ReceivablesAgingReportPage(),
              ),
              GoRoute(
                path: 'category-comparison',
                builder: (_, __) => const CategoryComparisonReportPage(),
              ),
              GoRoute(
                path: 'profit-by-supplier',
                builder: (_, __) => const ProfitBySupplierReportPage(),
              ),
              GoRoute(
                path: 'expiring-stock',
                builder: (_, __) => const ExpiringStockReportPage(),
              ),
            ],
          ),
          GoRoute(
            path: '/promotions',
            builder: (_, __) => const PromotionsPage(),
          ),
          GoRoute(
            path: '/price-lists',
            builder: (_, __) => const PriceListsPage(),
          ),
          GoRoute(
            path: '/stock-counts',
            builder: (_, __) => const StockCountsPage(),
            routes: [
              GoRoute(
                path: ':sheetId',
                builder: (_, state) => StockCountDetailPage(
                  sheetId: state.pathParameters['sheetId']!,
                ),
              ),
            ],
          ),
          GoRoute(
            path: '/accounting',
            builder: (_, __) => const AccountingPage(),
          ),
          GoRoute(
            path: '/expenses',
            builder: (_, __) => const ExpensesPage(),
          ),
          GoRoute(
            path: '/shift',
            builder: (_, __) => const CashShiftPage(),
          ),
          GoRoute(
            path: '/settings',
            redirect: (_, __) => '/settings/system',
          ),
          GoRoute(
            path: '/settings/system',
            builder: (_, __) => const SystemSettingsPage(),
          ),
          GoRoute(
            path: '/settings/audit-logs',
            builder: (_, __) => const AuditLogPage(),
          ),
          GoRoute(
            path: '/settings/app-info',
            builder: (_, __) => const AppInfoPage(),
          ),
          GoRoute(
            path: '/settings/shop-info',
            builder: (_, __) => const ShopInfoPage(),
          ),
          GoRoute(
            path: '/settings/maintenance',
            builder: (_, __) => const MaintenancePage(),
          ),
          GoRoute(
            path: '/settings/branches',
            builder: (_, __) => const BranchesPage(),
          ),
        ],
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      body: Center(child: Text('Page not found: ${state.uri}')),
    ),
  );
});

class _AccessDeniedPage extends StatelessWidget {
  const _AccessDeniedPage();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.lock_outline,
                    size: 44,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l10n.accessDeniedTitle,
                    style: Theme.of(context).textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.accessDeniedDescription,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: () => context.go('/dashboard'),
                    icon: const Icon(Icons.dashboard_outlined),
                    label: Text(l10n.backToDashboard),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RouterRefresh extends ChangeNotifier {
  void notify() => notifyListeners();
}
