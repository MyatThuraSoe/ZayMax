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
import '../../features/products/presentation/pages/product_editor_page.dart';
import '../../features/products/presentation/pages/products_page.dart';
import '../../features/purchases/presentation/pages/create_purchase_page.dart';
import '../../features/purchases/presentation/pages/purchase_detail_page.dart';
import '../../features/purchases/presentation/pages/purchases_page.dart';
import '../../features/purchases/presentation/pages/supplier_return_page.dart';
import '../../features/purchases/presentation/pages/suppliers_page.dart';
import '../../features/reports/presentation/pages/reports_page.dart';
import '../../features/settings/presentation/pages/app_info_page.dart';
import '../../features/settings/presentation/pages/shop_info_page.dart';
import '../../features/returns/presentation/pages/sale_return_page.dart';
import '../../features/sales/presentation/pages/pos_page.dart';
import '../../features/sales/presentation/pages/sales_history_page.dart';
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
              return '/dashboard';
            }
          }
          if (location.startsWith('/purchases') &&
              !session.can(ZxPermission.managePurchases.code)) {
            return '/dashboard';
          }
          if (location.startsWith('/pos') &&
              !session.can(ZxPermission.processSales.code)) {
            return '/dashboard';
          }
          if (location.startsWith('/sales/') &&
              location.endsWith('/return') &&
              !session.can(ZxPermission.refundTransactions.code)) {
            return '/dashboard';
          }
          if (location.startsWith('/sales') &&
              !session.can(ZxPermission.processSales.code) &&
              !session.can(ZxPermission.viewReports.code) &&
              !session.can(ZxPermission.refundTransactions.code)) {
            return '/dashboard';
          }
          if (location.startsWith('/customers')) {
            final mutation =
                location == '/customers/new' || location.endsWith('/edit');
            if (!session.can(ZxPermission.viewCustomers.code) ||
                (mutation && !session.can(ZxPermission.manageCustomers.code))) {
              return '/dashboard';
            }
          }
          if (location.startsWith('/orders') &&
              !session.can(ZxPermission.manageOrders.code)) {
            return '/dashboard';
          }
          if (location.startsWith('/deliveries') &&
              !session.can(ZxPermission.manageDeliveries.code)) {
            return '/dashboard';
          }
          if (location.startsWith('/reports') &&
              !session.can(ZxPermission.viewReports.code) &&
              !session.can(ZxPermission.viewAccounting.code)) {
            return '/dashboard';
          }
          if (location.startsWith('/accounting') &&
              !session.can(ZxPermission.viewAccounting.code)) {
            return '/dashboard';
          }
          if (location.startsWith('/expenses') &&
              !session.can(ZxPermission.manageExpenses.code)) {
            return '/dashboard';
          }
          if (location.startsWith('/settings/branches') &&
              !session.can(ZxPermission.manageBranches.code)) {
            return '/dashboard';
          }
          if (location.startsWith('/settings/maintenance') &&
              !session.can(ZxPermission.manageSettings.code)) {
            return '/dashboard';
          }
          if (location.startsWith('/settings/shop-info') &&
              !session.can(ZxPermission.manageSettings.code)) {
            return '/dashboard';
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
                path: ':productId',
                builder: (_, state) => ProductEditorPage(
                  productId: state.pathParameters['productId'],
                ),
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
            path: '/settings',
            redirect: (_, __) => '/settings/app-info',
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

class _RouterRefresh extends ChangeNotifier {
  void notify() => notifyListeners();
}
