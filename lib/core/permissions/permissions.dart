enum ZxPermission {
  viewProducts('view_products', 'View products'),
  createProducts('create_products', 'Create products'),
  editProducts('edit_products', 'Edit products'),
  deleteProducts('delete_products', 'Delete products'),
  processSales('process_sales', 'Process sales'),
  applyDiscounts('apply_discounts', 'Apply discounts'),
  refundTransactions('refund_transactions', 'Refund transactions'),
  viewInventory('view_inventory', 'View inventory'),
  manageInventory('manage_inventory', 'Manage inventory'),
  viewCostPrices('view_cost_prices', 'View cost prices'),
  viewProfitReports('view_profit_reports', 'View profit reports'),
  managePurchases('manage_purchases', 'Manage purchases'),
  viewCustomers('view_customers', 'View customers'),
  manageCustomers('manage_customers', 'Manage customers'),
  manageOrders('manage_orders', 'Manage orders'),
  manageDeliveries('manage_deliveries', 'Manage deliveries'),
  viewReports('view_reports', 'View reports'),
  manageExpenses('manage_expenses', 'Manage expenses'),
  viewAccounting('view_accounting', 'View accounting'),
  manageAccounting('manage_accounting', 'Manage accounting'),
  manageEmployees('manage_employees', 'Manage employees'),
  manageRoles('manage_roles', 'Manage roles'),
  manageBranches('manage_branches', 'Manage branches'),
  manageSettings('manage_settings', 'Manage settings'),
  manageShifts('manage_shifts', 'Manage cash shifts'),
  voidSales('void_sales', 'Void sales'),
  viewAuditLogs('view_audit_logs', 'View audit logs'),
  managePromotions('manage_promotions', 'Manage promotions'),
  managePriceLists('manage_price_lists', 'Manage price lists'),
  manageStockCounts('manage_stock_counts', 'Manage stock counts');

  const ZxPermission(this.code, this.label);
  final String code;
  final String label;

  static ZxPermission? fromCode(String code) {
    for (final permission in ZxPermission.values) {
      if (permission.code == code) return permission;
    }
    return null;
  }
}

abstract final class DefaultRoles {
  static const owner = 'Owner';
  static const branchManager = 'Branch Manager';
  static const cashier = 'Cashier';
  static const inventoryStaff = 'Inventory Staff';
  static const salesStaff = 'Sales Staff';
  static const accountant = 'Accountant';

  static const Map<String, Set<ZxPermission>> permissions = {
    owner: {...ZxPermission.values},
    branchManager: {
      ZxPermission.viewProducts,
      ZxPermission.createProducts,
      ZxPermission.editProducts,
      ZxPermission.processSales,
      ZxPermission.applyDiscounts,
      ZxPermission.refundTransactions,
      ZxPermission.viewInventory,
      ZxPermission.manageInventory,
      ZxPermission.viewCostPrices,
      ZxPermission.viewProfitReports,
      ZxPermission.managePurchases,
      ZxPermission.viewCustomers,
      ZxPermission.manageCustomers,
      ZxPermission.manageOrders,
      ZxPermission.manageDeliveries,
      ZxPermission.viewReports,
      ZxPermission.manageExpenses,
      ZxPermission.viewAccounting,
      ZxPermission.manageEmployees,
      ZxPermission.manageShifts,
      ZxPermission.voidSales,
      ZxPermission.viewAuditLogs,
      ZxPermission.managePromotions,
      ZxPermission.managePriceLists,
      ZxPermission.manageStockCounts,
    },
    cashier: {
      ZxPermission.viewProducts,
      ZxPermission.processSales,
      ZxPermission.viewInventory,
      ZxPermission.viewCustomers,
    },
    inventoryStaff: {
      ZxPermission.viewProducts,
      ZxPermission.createProducts,
      ZxPermission.editProducts,
      ZxPermission.viewInventory,
      ZxPermission.manageInventory,
      ZxPermission.viewCostPrices,
      ZxPermission.manageStockCounts,
    },
    salesStaff: {
      ZxPermission.viewProducts,
      ZxPermission.processSales,
      ZxPermission.applyDiscounts,
      ZxPermission.viewInventory,
      ZxPermission.viewCustomers,
      ZxPermission.manageCustomers,
      ZxPermission.manageOrders,
      ZxPermission.manageDeliveries,
    },
    accountant: {
      ZxPermission.viewProducts,
      ZxPermission.viewInventory,
      ZxPermission.viewCostPrices,
      ZxPermission.viewProfitReports,
      ZxPermission.managePurchases,
      ZxPermission.viewReports,
      ZxPermission.manageExpenses,
      ZxPermission.viewAccounting,
      ZxPermission.manageAccounting,
    },
  };

  static Map<String, Set<ZxPermission>> get backfillV7 => {
        for (final entry in permissions.entries)
          if (entry.key != owner &&
              entry.value.contains(ZxPermission.viewInventory))
            entry.key: {ZxPermission.viewInventory},
      };

  static const Map<String, Set<ZxPermission>> backfillV8 = {
    branchManager: {
      ZxPermission.manageOrders,
      ZxPermission.manageDeliveries,
    },
    salesStaff: {
      ZxPermission.manageOrders,
      ZxPermission.manageDeliveries,
    },
  };

  static const Map<String, Set<ZxPermission>> backfillV9 = {
    branchManager: {
      ZxPermission.manageExpenses,
      ZxPermission.viewAccounting,
    },
    accountant: {
      ZxPermission.manageExpenses,
      ZxPermission.viewAccounting,
    },
  };

  static const Map<String, Set<ZxPermission>> backfillV13 = {
    accountant: {
      ZxPermission.manageAccounting,
    },
  };

  static const Map<String, Set<ZxPermission>> backfillV23 = {
    branchManager: {
      ZxPermission.manageShifts,
      ZxPermission.voidSales,
      ZxPermission.viewAuditLogs,
    },
  };

  static const Map<String, Set<ZxPermission>> backfillV25 = {
    branchManager: {
      ZxPermission.managePromotions,
      ZxPermission.managePriceLists,
      ZxPermission.manageStockCounts,
    },
    inventoryStaff: {
      ZxPermission.manageStockCounts,
    },
  };
}
