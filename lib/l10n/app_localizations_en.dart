// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get navDashboard => 'Dashboard';

  @override
  String get navPos => 'POS';

  @override
  String get navSales => 'Sales';

  @override
  String get navOrders => 'Orders';

  @override
  String get navDeliveries => 'Deliveries';

  @override
  String get navCustomers => 'Customers';

  @override
  String get navPurchases => 'Purchases';

  @override
  String get navProducts => 'Products';

  @override
  String get navInventory => 'Inventory';

  @override
  String get navExpenses => 'Expenses';

  @override
  String get navReports => 'Reports';

  @override
  String get navAccounting => 'Accounting';

  @override
  String get navBranches => 'Branches';

  @override
  String get navShopInfo => 'Shop info';

  @override
  String get navMaintenance => 'Maintenance';

  @override
  String get navAppInfo => 'App info';

  @override
  String get hideMenuLabels => 'Hide labels';

  @override
  String get showMenuLabels => 'Show labels';

  @override
  String get hideMenuLabelsTooltip => 'Hide menu labels';

  @override
  String get showMenuLabelsTooltip => 'Show menu labels';

  @override
  String get employeeAccounts => 'Employee accounts';

  @override
  String get changePassword => 'Change password';

  @override
  String get setQuickPin => 'Set quick PIN';

  @override
  String get lockSession => 'Lock session';

  @override
  String get switchBusiness => 'Switch business';

  @override
  String get noBranch => 'No branch';

  @override
  String get languageTitle => 'Language';

  @override
  String get languageDescription =>
      'Choose the language used in supported screens.';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageBurmese => 'မြန်မာ';

  @override
  String get localeSaveFailed => 'Could not save the language preference.';

  @override
  String get posTitle => 'Point of sale';

  @override
  String get posSubtitle => 'Search, scan and complete a cash sale offline.';

  @override
  String get salesHistory => 'Sales history';

  @override
  String get posSearchHint => 'Search product, SKU or scan barcode';

  @override
  String get productsLoadError => 'Could not load products';

  @override
  String get noProductsFound => 'No products found';

  @override
  String get noProductsFoundHint =>
      'Create active products or try another name, SKU or barcode.';

  @override
  String get cancel => 'Cancel';

  @override
  String get currentPassword => 'Current password';

  @override
  String get quickPinInputHint => 'Quick PIN (4 to 8 digits)';

  @override
  String get savePin => 'Save PIN';

  @override
  String get quickPinSaved => 'Quick PIN saved.';

  @override
  String get changePasswordTitle => 'Change password';

  @override
  String get newPasswordHint => 'New password (8+ characters)';

  @override
  String get recoveryCodeHint => 'New owner recovery code (optional)';

  @override
  String get updatePassword => 'Update password';

  @override
  String get passwordUpdated => 'Password updated.';

  @override
  String get switchUserTitle => 'Switch user';

  @override
  String get username => 'Username';

  @override
  String get quickPin => 'Quick PIN';

  @override
  String get switching => 'Switching...';

  @override
  String get switchUser => 'Switch user';

  @override
  String get incorrectPassword => 'Incorrect password.';

  @override
  String get incorrectUsernameOrPin => 'Incorrect username or quick PIN.';

  @override
  String get sessionLocked => 'Session locked';

  @override
  String get enterPasswordToContinue => 'Enter your password to continue.';

  @override
  String get password => 'Password';

  @override
  String get checking => 'Checking...';

  @override
  String get unlock => 'Unlock';

  @override
  String get switchUserWithQuickPin => 'Switch user with quick PIN';

  @override
  String get signOut => 'Sign out';

  @override
  String salesPageSubtitle(Object branch) {
    return 'Completed transactions for $branch.';
  }

  @override
  String get salesTodayTransactions => 'Today\'s transactions';

  @override
  String get salesTodayRevenue => 'Today\'s revenue';

  @override
  String get salesSearchHint => 'Search receipt, customer or cashier';

  @override
  String get dateRange => 'Date range';

  @override
  String get clearFilters => 'Clear filters';

  @override
  String get salesLoadError => 'Could not load sales';

  @override
  String get noSalesYet => 'No sales yet';

  @override
  String get noMatchingSales => 'No matching sales';

  @override
  String get salesEmptyHint =>
      'Completed sales appear here with receipt numbers.';

  @override
  String get filtersEmptyHint =>
      'Try changing or clearing the selected filters.';

  @override
  String get startSelling => 'Start selling';

  @override
  String get receipt => 'Receipt';

  @override
  String get completed => 'Completed';

  @override
  String get cashier => 'Cashier';

  @override
  String get openPos => 'Open POS';

  @override
  String get purchasesSubtitle => 'Supplier orders and stock receiving.';

  @override
  String get suppliers => 'Suppliers';

  @override
  String get suppliersSubtitle =>
      'Manage supplier contacts and purchase history.';

  @override
  String get addSupplier => 'Add supplier';

  @override
  String get searchSuppliers => 'Search suppliers';

  @override
  String get suppliersLoadError => 'Could not load suppliers';

  @override
  String get noSuppliersYet => 'No suppliers yet';

  @override
  String get suppliersEmptyHint =>
      'Add a supplier to start recording purchases.';

  @override
  String get editSupplier => 'Edit supplier';

  @override
  String get deactivateSupplier => 'Deactivate supplier';

  @override
  String get reactivateSupplier => 'Reactivate supplier';

  @override
  String get addSupplierTitle => 'Add supplier';

  @override
  String get editSupplierTitle => 'Edit supplier';

  @override
  String get supplierName => 'Supplier name';

  @override
  String get supplierContactPerson => 'Contact person (optional)';

  @override
  String get supplierStatusInactive => 'Inactive';

  @override
  String get supplierDeactivateTitle => 'Deactivate supplier?';

  @override
  String get supplierReactivateTitle => 'Reactivate supplier?';

  @override
  String get supplierDeactivateMessage =>
      'This supplier will be hidden from new purchases. Existing purchase history will be kept.';

  @override
  String get supplierReactivateMessage =>
      'This supplier will be available for new purchases again.';

  @override
  String get supplierAddedMessage => 'Supplier added.';

  @override
  String get supplierUpdatedMessage => 'Supplier updated.';

  @override
  String get supplierDeactivatedMessage => 'Supplier deactivated.';

  @override
  String get supplierReactivatedMessage => 'Supplier reactivated.';

  @override
  String get manageSuppliers => 'Manage suppliers';

  @override
  String get addSupplierBeforePurchase =>
      'Add a supplier before creating a purchase.';

  @override
  String supplierPurchaseSummary(
      Object purchases, Object total, Object returned, Object balance) {
    return '$purchases purchases · total $total · returned $returned · balance $balance';
  }

  @override
  String get newPurchase => 'New purchase';

  @override
  String get purchasesLoadError => 'Could not load purchases';

  @override
  String get noPurchasesYet => 'No purchases yet';

  @override
  String get purchasesEmptyHint =>
      'Record a supplier purchase to receive stock into a branch.';

  @override
  String get number => 'Number';

  @override
  String get supplier => 'Supplier';

  @override
  String get received => 'Received';

  @override
  String get draft => 'Draft';

  @override
  String get balance => 'Balance';

  @override
  String get customersSubtitle =>
      'Contact details, orders and account history.';

  @override
  String get newCustomer => 'New customer';

  @override
  String get customerSearchHint => 'Search by name, phone or email';

  @override
  String get customersLoadError => 'Could not load customers';

  @override
  String get noCustomersYet => 'No customers yet';

  @override
  String get customersEmptyHint =>
      'Create a customer or record a walk-in sale.';

  @override
  String get customer => 'Customer';

  @override
  String get phone => 'Phone';

  @override
  String get orders => 'Orders';

  @override
  String get active => 'Active';

  @override
  String get inactive => 'Inactive';

  @override
  String productsSubtitle(Object shop) {
    return 'Catalog, variants, SKUs and barcodes for $shop.';
  }

  @override
  String get categoriesAndUnits => 'Categories & units';

  @override
  String get newProduct => 'New product';

  @override
  String get productSearchHint => 'Search by name, SKU or barcode';

  @override
  String get category => 'Category';

  @override
  String get allCategories => 'All categories';

  @override
  String get activeOnly => 'Active only';

  @override
  String get productsLoadErrorPage => 'Could not load products';

  @override
  String get noProductsYetPage => 'No products yet';

  @override
  String get noMatches => 'No matches';

  @override
  String get productsEmptyHint => 'Create your first product to start selling.';

  @override
  String get tryProductSearch => 'Try a different name, SKU or barcode.';

  @override
  String get product => 'Product';

  @override
  String get variants => 'Variants';

  @override
  String get price => 'Price';

  @override
  String get cost => 'Cost';

  @override
  String get status => 'Status';

  @override
  String get simple => 'Simple';

  @override
  String get inventorySubtitle =>
      'Stock by branch and sellable product variant. Every change is recorded.';

  @override
  String get movementHistory => 'Movement history';

  @override
  String get transfer => 'Transfer';

  @override
  String get adjustStock => 'Adjust stock';

  @override
  String get sellableVariants => 'Sellable variants';

  @override
  String get unitsOnHand => 'Units on hand';

  @override
  String get lowStock => 'Low stock';

  @override
  String get stockValueAtCost => 'Stock value at cost';

  @override
  String get branch => 'Branch';

  @override
  String get inventorySearchHint =>
      'Search by product, variant, SKU or barcode';

  @override
  String get lowStockOnly => 'Low stock only';

  @override
  String get inventoryLoadError => 'Could not load inventory';

  @override
  String get noInventoryItems => 'No inventory items';

  @override
  String get inventoryEmptyHint =>
      'Create active products first. New variants begin with zero stock.';

  @override
  String get tryInventorySearch => 'Try another product name, SKU or barcode.';

  @override
  String get recordOpeningStock => 'Record opening stock';

  @override
  String get productVariant => 'Product / variant';

  @override
  String get onHand => 'On hand';

  @override
  String get lowStockLevel => 'Low-stock level';

  @override
  String get stockValue => 'Stock value';

  @override
  String get adjustThisItem => 'Adjust this item';

  @override
  String get outOfStock => 'Out of stock';

  @override
  String get inStock => 'In stock';

  @override
  String get ordersSubtitle =>
      'Facebook, Messenger, phone and other recorded orders.';

  @override
  String get newOrder => 'New order';

  @override
  String get ordersLoadError => 'Could not load orders';

  @override
  String get noOrdersYet => 'No orders yet';

  @override
  String get ordersEmptyHint =>
      'Record an order from Facebook, Messenger or phone.';

  @override
  String get order => 'Order';

  @override
  String get source => 'Source';

  @override
  String get payment => 'Payment';

  @override
  String get deliveriesSubtitle => 'Shipments created from recorded orders.';

  @override
  String get deliveriesLoadError => 'Could not load deliveries';

  @override
  String get noDeliveriesYet => 'No deliveries yet';

  @override
  String get deliveriesEmptyHint =>
      'Open an order with a delivery address to create one.';

  @override
  String get delivery => 'Delivery';

  @override
  String get recipient => 'Recipient';

  @override
  String get courier => 'Courier';

  @override
  String get returnItems => 'Return items';

  @override
  String get returnSubtitle => 'Refund and optionally restock returned goods.';

  @override
  String get backToReceipt => 'Back to receipt';

  @override
  String get saleLoadError => 'Could not load sale';

  @override
  String get saleNotFound => 'Sale not found';

  @override
  String get saleNotFoundHint =>
      'This sale does not belong to the active business.';

  @override
  String get nothingToReturn => 'Nothing left to return';

  @override
  String get alreadyReturnedHint =>
      'All items on this sale have already been returned.';

  @override
  String get returnReason => 'Return reason';

  @override
  String get processing => 'Processing...';

  @override
  String get completeReturn => 'Complete return';

  @override
  String tooManyToReturn(Object product) {
    return 'Too many $product to return.';
  }

  @override
  String get selectItemsToReturn => 'Select at least one item to return.';

  @override
  String refundedAmount(Object amount, Object number) {
    return 'Refunded $amount ($number).';
  }

  @override
  String get accountingLedger => 'Accounting ledger';

  @override
  String get accountingSubtitle =>
      'Double-entry monthly ledger derived from real transactions.';

  @override
  String get monthlyAccountTotals => 'Monthly account totals';

  @override
  String summaryLoadError(Object error) {
    return 'Could not load summary: $error';
  }

  @override
  String get selectBusiness => 'Select a business.';

  @override
  String debitsCredits(Object credits, Object debits) {
    return 'Debits $debits · Credits $credits';
  }

  @override
  String get checkingMonthStatus => 'Checking month status…';

  @override
  String checkMonthError(Object error) {
    return 'Could not check month status: $error';
  }

  @override
  String get monthClosed => 'This month is closed.';

  @override
  String get reopenMonth => 'Reopen this month';

  @override
  String get closeMonth => 'Close this month';

  @override
  String get journal => 'Journal';

  @override
  String journalLoadError(Object error) {
    return 'Could not load journal: $error';
  }

  @override
  String get noAccountingEntries => 'No accounting entries for this month.';

  @override
  String get expensesSubtitle => 'Branch expenses and cash outflows.';

  @override
  String get recordExpense => 'Record expense';

  @override
  String get expensesLoadError => 'Could not load expenses';

  @override
  String get noExpensesYet => 'No expenses yet';

  @override
  String get expensesEmptyHint =>
      'Record rent, utilities and other operating costs.';

  @override
  String get date => 'Date';

  @override
  String get description => 'Description';

  @override
  String get method => 'Method';

  @override
  String get amount => 'Amount';

  @override
  String get save => 'Save';

  @override
  String get expenseRecorded => 'Expense recorded.';

  @override
  String get accessDeniedTitle => 'Access not available';

  @override
  String get accessDeniedDescription =>
      'Your current role does not have permission to open this page. Ask your administrator to grant the required access.';

  @override
  String get backToDashboard => 'Back to dashboard';

  @override
  String get reportsTitle => 'Reports & accounting';

  @override
  String get reportsSubtitle =>
      'Revenue, profit, cash flow and inventory value from real transactions.';

  @override
  String get exportCsv => 'Export CSV';

  @override
  String get netRevenue => 'Net revenue';

  @override
  String get transactions => 'Transactions';

  @override
  String get returns => 'Returns';

  @override
  String get profitReportsAccessDenied =>
      'Profit and COGS details are hidden because your role does not include permission to view profit reports. Ask an administrator to grant access.';

  @override
  String get costPricesAccessDenied =>
      'Inventory cost details are hidden because your role does not include permission to view cost prices. Ask an administrator to grant access.';

  @override
  String get cogs => 'COGS';

  @override
  String get grossProfit => 'Gross profit';

  @override
  String get netProfit => 'Net profit';

  @override
  String get dailySales => 'Daily sales';

  @override
  String get noSalesInPeriod => 'No sales in this period.';

  @override
  String get topProducts => 'Top products';

  @override
  String topProductNetUnits(Object count, Object sku) {
    return 'Net units: $count · SKU $sku';
  }

  @override
  String get expensesByCategory => 'Expenses by category';

  @override
  String get cashFlow => 'Cash flow';

  @override
  String get branchesTitle => 'Branches';

  @override
  String get branchesSubtitle =>
      'Create locations and control which branches employees can use.';

  @override
  String get addBranch => 'Add branch';

  @override
  String get businessLocations => 'Business locations';

  @override
  String get branchesLoadError => 'Could not load branches';

  @override
  String get noBranches => 'No branches';

  @override
  String get createFirstLocation => 'Create the first business location.';

  @override
  String get employeeAccess => 'Employee access';

  @override
  String get employeeBranchAccessHint =>
      'Employees can see and operate only in their assigned branches. Owners always have access to every branch.';

  @override
  String get employeesLoadError => 'Could not load employees';

  @override
  String get renameBranch => 'Rename branch';

  @override
  String get branchName => 'Branch name';

  @override
  String get branchNameRequired => 'Branch name is required.';

  @override
  String get branchCreated => 'Branch created.';

  @override
  String get branchRenamed => 'Branch renamed.';

  @override
  String get maintenanceSubtitle =>
      'Printer setup, database backup and cloud readiness.';

  @override
  String get backupRestore => 'Database backup and restore';

  @override
  String get backupDescription =>
      'A backup is a consistent SQLite snapshot. Restoring first creates a safety backup of the current database.';

  @override
  String get checkingBackup => 'Checking automatic backup status...';

  @override
  String backupStatusUnavailable(Object error) {
    return 'Automatic backup status unavailable: $error';
  }

  @override
  String get noRecentBackup =>
      'Warning: no recent automatic database backup is available.';

  @override
  String lastAutomaticBackup(Object date) {
    return 'Last automatic backup: $date';
  }

  @override
  String get createBackup => 'Create backup';

  @override
  String get restoreBackup => 'Restore backup';

  @override
  String get cloudReadiness => 'Cloud readiness';

  @override
  String get loadingDeviceIdentity => 'Loading device identity...';

  @override
  String deviceIdentityError(Object error) {
    return 'Device identity error: $error';
  }

  @override
  String deviceId(Object id) {
    return 'Device ID: $id';
  }

  @override
  String get loadingSyncQueue => 'Loading sync queue...';

  @override
  String syncQueueError(Object error) {
    return 'Sync queue error: $error';
  }

  @override
  String pendingSyncChanges(Object count) {
    return 'Pending sync changes: $count';
  }

  @override
  String get shopInfoTitle => 'Shop information';

  @override
  String get shopInfoSubtitle =>
      'Business identity, contact details, currency, tax and discount defaults.';

  @override
  String get saving => 'Saving...';

  @override
  String get shopDetails => 'Shop details';

  @override
  String get shopName => 'Shop name';

  @override
  String get shopType => 'Shop type';

  @override
  String get currency => 'Currency';

  @override
  String get taxPercentage => 'Tax percentage';

  @override
  String get address => 'Address';

  @override
  String get email => 'Email';

  @override
  String get discountDefaults => 'Discount defaults';

  @override
  String get enableShopDiscount => 'Enable shop discount';

  @override
  String get discountType => 'Discount type';

  @override
  String get discountPercentage => 'Discount percentage';

  @override
  String get discountValue => 'Discount value';

  @override
  String get shopLogo => 'Shop logo';

  @override
  String get chooseLogo => 'Choose logo';

  @override
  String get removeLogo => 'Remove logo';

  @override
  String get shopInformationLoadError => 'Could not load shop information';

  @override
  String get shopNotFound => 'Shop not found';

  @override
  String get selectBusinessToEditShop =>
      'Select a business before editing shop information.';

  @override
  String get shopNameRequired => 'Shop name is required.';

  @override
  String get taxRangeError => 'Tax percentage must be between 0 and 100.';

  @override
  String get validDiscountError => 'Enter a valid discount value.';

  @override
  String get shopInformationSaved => 'Shop information saved.';

  @override
  String get shopLogoUpdated => 'Shop logo updated.';

  @override
  String get shopLogoRemoved => 'Shop logo removed.';

  @override
  String get languageAndAppInfo => 'Language & app info';

  @override
  String get total => 'Total';

  @override
  String get items => 'Items';

  @override
  String get closeAccountingMonthPrompt => 'Close accounting month?';

  @override
  String confirmMonthClose(Object month) {
    return 'Type $month to confirm. The current month cannot be closed.';
  }

  @override
  String get month => 'Month';

  @override
  String get monthClosedSuccessfully => 'Month closed successfully.';

  @override
  String get reopenAccountingMonthPrompt => 'Reopen accounting month?';

  @override
  String reopenMonthConfirm(Object month) {
    return 'Reopen $month to allow transactions to be recorded in this period?';
  }

  @override
  String get reopenMonthSuccessfully => 'Month reopened successfully.';

  @override
  String get createExpenseCategory => 'Create expense category';

  @override
  String get categoryName => 'Category name';

  @override
  String get create => 'Create';

  @override
  String get mainBranch => 'Main';

  @override
  String get branchClosed => 'Closed';

  @override
  String assignedEmployees(Object count) {
    return '$count assigned employees';
  }

  @override
  String stockUnitsCount(Object count) {
    return '$count stock units';
  }

  @override
  String get rename => 'Rename';

  @override
  String get close => 'Close';

  @override
  String get reopen => 'Reopen';

  @override
  String get branchClosePrompt => 'Close branch?';

  @override
  String get branchCloseWarning =>
      'Employees will no longer be able to use this branch. The branch must hold no stock.';

  @override
  String get branchReopened => 'Branch reopened.';

  @override
  String get branchClosedNotice => 'Branch closed.';

  @override
  String get noEmployees => 'No employees';

  @override
  String get employeesEmptyHint =>
      'Employee accounts will appear here after they are created.';

  @override
  String get employee => 'Employee';

  @override
  String get ownerAllBranches => 'Owner · all branches';

  @override
  String get deactivated => 'Deactivated';

  @override
  String reportDateRange(Object end, Object start) {
    return '$start to $end';
  }

  @override
  String get cogsAbbrev => 'COGS';

  @override
  String get inflows => 'Inflows';

  @override
  String get outflows => 'Outflows';

  @override
  String get net => 'Net';

  @override
  String inventoryValuation(Object branch) {
    return 'Inventory valuation · $branch';
  }

  @override
  String get branchPerformance => 'Branch performance';

  @override
  String transactionsAndExpenses(Object amount, Object count) {
    return '$count transactions · expenses $amount';
  }

  @override
  String reportLoadError(Object error) {
    return 'Could not load report: $error';
  }

  @override
  String reportExported(Object path) {
    return 'Report exported to $path';
  }

  @override
  String reportExportError(Object error) {
    return 'Could not export report: $error';
  }

  @override
  String get discountValueError => 'Enter a valid discount value.';

  @override
  String get shopInformationSavedNotice => 'Shop information saved.';

  @override
  String backupCreatedAt(Object path) {
    return 'Backup created at $path';
  }

  @override
  String backupCreateError(Object error) {
    return 'Could not create backup: $error';
  }

  @override
  String get restoreDatabasePrompt => 'Restore database?';

  @override
  String get restoreDatabaseWarning =>
      'This replaces the current local database. ZayMax will create and keep a safety backup before restoring. Type RESTORE to confirm.';

  @override
  String get saveChanges => 'Save changes';

  @override
  String returnableQuantityAndPrice(Object price, Object quantity) {
    return '$quantity returnable · $price each';
  }

  @override
  String get quantity => 'Qty';

  @override
  String get restock => 'Restock';

  @override
  String get images => 'Images';

  @override
  String get backupDone => 'Backup created.';

  @override
  String get restoreDone => 'Database restored.';

  @override
  String get printerConfiguration => 'Printer configuration';

  @override
  String get typeRestoreToContinue => 'Type RESTORE to continue';

  @override
  String restoreDatabaseError(Object error) {
    return 'Could not restore database: $error';
  }

  @override
  String get thisBranch => 'this branch';

  @override
  String get yourShop => 'your shop';

  @override
  String pageNumber(Object page) {
    return 'Page $page';
  }

  @override
  String get previousPage => 'Previous';

  @override
  String get nextPage => 'Next';

  @override
  String get receiptTitle => 'Receipt';

  @override
  String get storedSaleRecord => 'Stored sale record.';

  @override
  String get allSales => 'All sales';

  @override
  String get printReceipt => 'Print receipt';

  @override
  String get receiptLoadError => 'Could not load the receipt';

  @override
  String get receiptNotInBusiness =>
      'This sale does not belong to the active business.';

  @override
  String get receiptSentToPrinter => 'Receipt sent to printer.';

  @override
  String get printingCancelled => 'Printing cancelled.';

  @override
  String get printing => 'Printing...';

  @override
  String get print => 'Print';

  @override
  String couldNotPrintReceipt(Object error) {
    return 'Could not print receipt: $error';
  }

  @override
  String get receiptPreviewNotReady =>
      'The receipt preview is not ready to print.';

  @override
  String get couldNotEncodeReceiptPreview =>
      'Could not encode the receipt preview.';

  @override
  String get walkIn => 'Walk-in';

  @override
  String get subtotal => 'Subtotal';

  @override
  String get discount => 'Discount';

  @override
  String get tax => 'Tax';

  @override
  String get paid => 'Paid';

  @override
  String get onAccount => 'On account';

  @override
  String get change => 'Change';

  @override
  String notePrefix(Object note) {
    return 'Note: $note';
  }

  @override
  String get thankYouForPurchase => 'Thank you for your purchase';

  @override
  String get navCashShift => 'Cash Shift';

  @override
  String get navSystemSettings => 'Settings';

  @override
  String get navAuditLogs => 'Audit Logs';

  @override
  String get cashShiftTitle => 'Cash shift';

  @override
  String get cashShiftSubtitle =>
      'Manage your cash drawer and review shift history.';

  @override
  String get systemSettingsTitle => 'System settings';

  @override
  String get systemSettingsSubtitle =>
      'Configure cash operations, discounts, backup, and security.';

  @override
  String get auditLogsTitle => 'Audit logs';

  @override
  String get auditLogsSubtitle =>
      'Review important changes made in this business.';

  @override
  String shiftOpenChip(Object time) {
    return 'Shift open · $time';
  }

  @override
  String get shiftOpenWarning =>
      'This shift has been open for more than 12 hours.';

  @override
  String get voidSaleAction => 'Void sale';

  @override
  String get voidSaleReasonRequired => 'Reason (required)';

  @override
  String get saleVoidedNotice => 'Sale voided.';

  @override
  String get voidedSaleBanner => 'VOIDED';

  @override
  String get navPromotions => 'Promotions';

  @override
  String get navPriceLists => 'Price Lists';

  @override
  String get navStockCounts => 'Stock Counts';

  @override
  String get backupStatusTitle => 'Backup status';

  @override
  String get backupEnabledLabel => 'Automatic backups';

  @override
  String get backupEnabledHelp =>
      'Create backups automatically on the schedule below.';

  @override
  String backupLastSuccess(Object date) {
    return 'Last success: $date';
  }

  @override
  String backupLastAttempt(Object date) {
    return 'Last attempt: $date';
  }

  @override
  String get backupNever => 'Never';

  @override
  String backupLastError(Object error) {
    return 'Last error: $error';
  }

  @override
  String backupNextDue(Object date) {
    return 'Next due: $date';
  }

  @override
  String get backupNotScheduled =>
      'Not scheduled (automatic backups are paused).';

  @override
  String get backupPassphraseMissingError =>
      'Encrypted backup is enabled but no passphrase is set.';

  @override
  String get backupRunNow => 'Run now';

  @override
  String get backupRunNowRunning => 'Running backup...';

  @override
  String backupRunNowSuccess(Object path) {
    return 'Backup created: $path';
  }

  @override
  String backupRunNowFailed(Object error) {
    return 'Backup failed: $error';
  }

  @override
  String get backupScheduleTitle => 'Backup schedule';

  @override
  String get backupFrequencyLabel => 'Frequency';

  @override
  String get backupFrequencyDaily => 'Daily';

  @override
  String get backupFrequencyWeekly => 'Weekly';

  @override
  String get backupFrequencyMonthly => 'Monthly';

  @override
  String get backupTimeLabel => 'Time of day (HH:mm)';

  @override
  String get backupRetentionLabel => 'Retention (automatic backups)';

  @override
  String get backupDestinationLabel => 'Destination folder';

  @override
  String get backupDestinationDefault => 'Default app backups folder';

  @override
  String get backupDestinationChoose => 'Choose folder';

  @override
  String get backupDestinationClear => 'Use default';

  @override
  String get backupEncryptionLabel => 'Encrypt scheduled backups';

  @override
  String get backupEncryptionHelp =>
      'Backups are sealed with AES-GCM using a passphrase stored on this device.';

  @override
  String get backupPassphraseSet => 'Set passphrase';

  @override
  String get backupPassphraseChange => 'Change passphrase';

  @override
  String get backupPassphraseClear => 'Clear passphrase';

  @override
  String get backupPassphraseConfigured =>
      'Passphrase configured on this device.';

  @override
  String get backupPassphraseNotConfigured =>
      'No passphrase configured on this device.';

  @override
  String get backupPassphraseDialogTitle => 'Scheduled backup passphrase';

  @override
  String get backupPassphraseField => 'Passphrase';

  @override
  String get backupPassphraseConfirmField => 'Confirm passphrase';

  @override
  String get backupPassphraseTooShort => 'Use at least 8 characters.';

  @override
  String get backupPassphraseMismatch => 'The passphrases do not match.';

  @override
  String get backupPassphraseSaved => 'Backup passphrase saved on this device.';

  @override
  String get backupPassphraseCleared => 'Backup passphrase cleared.';

  @override
  String get backupPassphraseClearConfirm =>
      'Clear the stored backup passphrase? Future encrypted automatic backups will fail until a passphrase is set again.';

  @override
  String get manualBackupPassphraseTitle => 'Optional passphrase';

  @override
  String get manualBackupPassphraseHelp =>
      'Enter a passphrase to seal this backup (.zmxenc). Leave empty for a plain SQLite file.';

  @override
  String get backupSealedBadge => 'SEALED';

  @override
  String get backupKindDatabase => 'DB';

  @override
  String get backupKindJson => 'JSON';

  @override
  String get backupSourceManual => 'MANUAL';

  @override
  String get backupSourceAutomatic => 'AUTO';

  @override
  String get backupBrowserTitle => 'Backup browser';

  @override
  String get backupBrowserEmpty =>
      'No backups found in the destination folder.';

  @override
  String get backupBrowserRefresh => 'Refresh';

  @override
  String get backupBrowserDelete => 'Delete';

  @override
  String get backupBrowserDeleteTitle => 'Delete backup?';

  @override
  String backupBrowserDeleteConfirm(Object name) {
    return 'Delete $name? This cannot be undone.';
  }

  @override
  String get backupBrowserDeleted => 'Backup deleted.';

  @override
  String get backupBrowserRestore => 'Restore';

  @override
  String backupSizeBytes(Object size) {
    return '$size bytes';
  }

  @override
  String get restorePassphraseTitle => 'Sealed backup';

  @override
  String get restorePassphrasePrompt =>
      'This backup is sealed. Enter its passphrase.';

  @override
  String get restoreWrongPassphrase =>
      'That passphrase is incorrect or the backup is damaged.';

  @override
  String get backupSqliteFileType => 'ZayMax database backup';

  @override
  String get backupJsonFileType => 'ZayMax JSON backup';

  @override
  String get jsonExportTitle => 'JSON export and import';

  @override
  String get jsonExportDescription =>
      'Export all business data as a readable JSON file, or import a previous export. Local secrets and device settings are never exported.';

  @override
  String get jsonExportAction => 'Export all (JSON)';

  @override
  String get jsonImportAction => 'Import JSON';

  @override
  String jsonExportDone(Object rows, Object path) {
    return 'Exported $rows rows to $path.';
  }

  @override
  String jsonExportError(Object error) {
    return 'Could not export data: $error';
  }

  @override
  String get jsonImportPreviewTitle => 'Import preview';

  @override
  String jsonImportExportedAt(Object date) {
    return 'Exported at: $date';
  }

  @override
  String jsonImportOrganization(Object id) {
    return 'Business id: $id';
  }

  @override
  String get jsonImportDifferentBusiness =>
      'This export belongs to another business. Check \"This is the same business\" to import it anyway.';

  @override
  String get jsonImportSameBusiness => 'This is the same business';

  @override
  String jsonImportTotalRows(Object count) {
    return '$count rows';
  }

  @override
  String get jsonImportModeMerge => 'Merge (safe)';

  @override
  String get jsonImportModeReplace => 'Replace everything';

  @override
  String get jsonImportMergeHelp =>
      'Adds missing rows and keeps the newer version on conflicts. Importing the same file twice changes nothing.';

  @override
  String get jsonImportReplaceHelp =>
      'Deletes this business\'s data, then imports the file. A safety database backup is created first.';

  @override
  String get jsonImportReplaceType => 'Type REPLACE to continue';

  @override
  String get jsonImportReplaceCheckbox => 'I understand this is irreversible';

  @override
  String get jsonImportConfirm => 'Import';

  @override
  String jsonImportDone(Object mode, Object applied, Object skipped) {
    return 'Import finished ($mode): $applied applied, $skipped skipped.';
  }

  @override
  String jsonImportAppliedDetails(Object details) {
    return 'Applied: $details';
  }

  @override
  String jsonImportFailed(Object error) {
    return 'Import failed: $error';
  }

  @override
  String jsonImportInvalid(Object error) {
    return 'This file is not a valid ZayMax JSON backup: $error';
  }

  @override
  String get manageSettingsRequired =>
      'You need the manage settings permission for this action.';

  @override
  String get continueAction => 'Continue';

  @override
  String get undo => 'UNDO';

  @override
  String get delete => 'Delete';

  @override
  String deletedItem(Object name) {
    return 'Deleted $name';
  }

  @override
  String get attachment => 'Attachment';

  @override
  String get viewAttachment => 'View attachment';

  @override
  String get attachmentMissing => 'Attachment file is missing.';

  @override
  String get attachmentOpenError => 'Could not open attachment.';

  @override
  String get openAttachment => 'Open externally';

  @override
  String get attachmentRemoved => 'Attachment removed.';

  @override
  String get removeAttachment => 'Remove';

  @override
  String get noAttachmentSelected => 'No receipt attached';

  @override
  String get attachmentPickFailed => 'Could not pick attachment.';

  @override
  String get attachReceipt => 'Attach receipt';

  @override
  String get changeAttachment => 'Change receipt';

  @override
  String get posShortcutsTitle => 'Keyboard shortcuts';

  @override
  String get posShortcutF2 => 'F2';

  @override
  String get posShortcutF2Desc => 'Focus search';

  @override
  String get posShortcutF4 => 'F4';

  @override
  String get posShortcutF4Desc => 'Hold current cart';

  @override
  String get posShortcutF9 => 'F9';

  @override
  String get posShortcutF9Desc => 'Checkout';

  @override
  String get posShortcutEsc => 'Esc';

  @override
  String get posShortcutEscDesc => 'Clear search / close dialog';

  @override
  String get posShortcutQuestion => '?';

  @override
  String get posShortcutQuestionDesc => 'Show this help';

  @override
  String get posShortcutEnter => 'Enter';

  @override
  String get posShortcutEnterDesc => 'Add product by barcode/SKU';
}
