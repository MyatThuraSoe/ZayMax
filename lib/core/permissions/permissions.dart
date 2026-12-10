enum ZxPermission {
  viewProducts('view_products', 'View products'),
  createProducts('create_products', 'Create products'),
  editProducts('edit_products', 'Edit products'),
  deleteProducts('delete_products', 'Delete products'),
  processSales('process_sales', 'Process sales'),
  applyDiscounts('apply_discounts', 'Apply discounts'),
  refundTransactions('refund_transactions', 'Refund transactions'),
  manageInventory('manage_inventory', 'Manage inventory'),
  viewCostPrices('view_cost_prices', 'View cost prices'),
  viewProfitReports('view_profit_reports', 'View profit reports'),
  managePurchases('manage_purchases', 'Manage purchases'),
  viewCustomers('view_customers', 'View customers'),
  manageCustomers('manage_customers', 'Manage customers'),
  viewReports('view_reports', 'View reports'),
  manageEmployees('manage_employees', 'Manage employees'),
  manageRoles('manage_roles', 'Manage roles'),
  manageBranches('manage_branches', 'Manage branches'),
  manageSettings('manage_settings', 'Manage settings');

  const ZxPermission(this.code, this.label);
  final String code;
  final String label;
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
      ZxPermission.manageInventory,
      ZxPermission.viewCostPrices,
      ZxPermission.viewProfitReports,
      ZxPermission.managePurchases,
      ZxPermission.viewCustomers,
      ZxPermission.manageCustomers,
      ZxPermission.viewReports,
      ZxPermission.manageEmployees,
    },
    cashier: {
      ZxPermission.viewProducts,
      ZxPermission.processSales,
      ZxPermission.viewCustomers,
    },
    inventoryStaff: {
      ZxPermission.viewProducts,
      ZxPermission.createProducts,
      ZxPermission.editProducts,
      ZxPermission.manageInventory,
      ZxPermission.viewCostPrices,
    },
    salesStaff: {
      ZxPermission.viewProducts,
      ZxPermission.processSales,
      ZxPermission.applyDiscounts,
      ZxPermission.viewCustomers,
      ZxPermission.manageCustomers,
    },
    accountant: {
      ZxPermission.viewProducts,
      ZxPermission.viewCostPrices,
      ZxPermission.viewProfitReports,
      ZxPermission.managePurchases,
      ZxPermission.viewReports,
    },
  };
}
