import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_my.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('my')
  ];

  /// No description provided for @navDashboard.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get navDashboard;

  /// No description provided for @navPos.
  ///
  /// In en, this message translates to:
  /// **'POS'**
  String get navPos;

  /// No description provided for @navSales.
  ///
  /// In en, this message translates to:
  /// **'Sales'**
  String get navSales;

  /// No description provided for @navOrders.
  ///
  /// In en, this message translates to:
  /// **'Orders'**
  String get navOrders;

  /// No description provided for @navDeliveries.
  ///
  /// In en, this message translates to:
  /// **'Deliveries'**
  String get navDeliveries;

  /// No description provided for @navCustomers.
  ///
  /// In en, this message translates to:
  /// **'Customers'**
  String get navCustomers;

  /// No description provided for @navPurchases.
  ///
  /// In en, this message translates to:
  /// **'Purchases'**
  String get navPurchases;

  /// No description provided for @navProducts.
  ///
  /// In en, this message translates to:
  /// **'Products'**
  String get navProducts;

  /// No description provided for @navInventory.
  ///
  /// In en, this message translates to:
  /// **'Inventory'**
  String get navInventory;

  /// No description provided for @navExpenses.
  ///
  /// In en, this message translates to:
  /// **'Expenses'**
  String get navExpenses;

  /// No description provided for @navReports.
  ///
  /// In en, this message translates to:
  /// **'Reports'**
  String get navReports;

  /// No description provided for @navAccounting.
  ///
  /// In en, this message translates to:
  /// **'Accounting'**
  String get navAccounting;

  /// No description provided for @navBranches.
  ///
  /// In en, this message translates to:
  /// **'Branches'**
  String get navBranches;

  /// No description provided for @navShopInfo.
  ///
  /// In en, this message translates to:
  /// **'Shop info'**
  String get navShopInfo;

  /// No description provided for @navMaintenance.
  ///
  /// In en, this message translates to:
  /// **'Maintenance'**
  String get navMaintenance;

  /// No description provided for @navAppInfo.
  ///
  /// In en, this message translates to:
  /// **'App info'**
  String get navAppInfo;

  /// No description provided for @hideMenuLabels.
  ///
  /// In en, this message translates to:
  /// **'Hide labels'**
  String get hideMenuLabels;

  /// No description provided for @showMenuLabels.
  ///
  /// In en, this message translates to:
  /// **'Show labels'**
  String get showMenuLabels;

  /// No description provided for @hideMenuLabelsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Hide menu labels'**
  String get hideMenuLabelsTooltip;

  /// No description provided for @showMenuLabelsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Show menu labels'**
  String get showMenuLabelsTooltip;

  /// No description provided for @employeeAccounts.
  ///
  /// In en, this message translates to:
  /// **'Employee accounts'**
  String get employeeAccounts;

  /// No description provided for @changePassword.
  ///
  /// In en, this message translates to:
  /// **'Change password'**
  String get changePassword;

  /// No description provided for @setQuickPin.
  ///
  /// In en, this message translates to:
  /// **'Set quick PIN'**
  String get setQuickPin;

  /// No description provided for @lockSession.
  ///
  /// In en, this message translates to:
  /// **'Lock session'**
  String get lockSession;

  /// No description provided for @switchBusiness.
  ///
  /// In en, this message translates to:
  /// **'Switch business'**
  String get switchBusiness;

  /// No description provided for @noBranch.
  ///
  /// In en, this message translates to:
  /// **'No branch'**
  String get noBranch;

  /// No description provided for @languageTitle.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get languageTitle;

  /// No description provided for @languageDescription.
  ///
  /// In en, this message translates to:
  /// **'Choose the language used in supported screens.'**
  String get languageDescription;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @languageBurmese.
  ///
  /// In en, this message translates to:
  /// **'မြန်မာ'**
  String get languageBurmese;

  /// No description provided for @localeSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the language preference.'**
  String get localeSaveFailed;

  /// No description provided for @posTitle.
  ///
  /// In en, this message translates to:
  /// **'Point of sale'**
  String get posTitle;

  /// No description provided for @posSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Search, scan and complete a cash sale offline.'**
  String get posSubtitle;

  /// No description provided for @salesHistory.
  ///
  /// In en, this message translates to:
  /// **'Sales history'**
  String get salesHistory;

  /// No description provided for @posSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search product, SKU or scan barcode'**
  String get posSearchHint;

  /// No description provided for @productsLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load products'**
  String get productsLoadError;

  /// No description provided for @noProductsFound.
  ///
  /// In en, this message translates to:
  /// **'No products found'**
  String get noProductsFound;

  /// No description provided for @noProductsFoundHint.
  ///
  /// In en, this message translates to:
  /// **'Create active products or try another name, SKU or barcode.'**
  String get noProductsFoundHint;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @currentPassword.
  ///
  /// In en, this message translates to:
  /// **'Current password'**
  String get currentPassword;

  /// No description provided for @quickPinInputHint.
  ///
  /// In en, this message translates to:
  /// **'Quick PIN (4 to 8 digits)'**
  String get quickPinInputHint;

  /// No description provided for @savePin.
  ///
  /// In en, this message translates to:
  /// **'Save PIN'**
  String get savePin;

  /// No description provided for @quickPinSaved.
  ///
  /// In en, this message translates to:
  /// **'Quick PIN saved.'**
  String get quickPinSaved;

  /// No description provided for @changePasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Change password'**
  String get changePasswordTitle;

  /// No description provided for @newPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'New password (8+ characters)'**
  String get newPasswordHint;

  /// No description provided for @recoveryCodeHint.
  ///
  /// In en, this message translates to:
  /// **'New owner recovery code (optional)'**
  String get recoveryCodeHint;

  /// No description provided for @updatePassword.
  ///
  /// In en, this message translates to:
  /// **'Update password'**
  String get updatePassword;

  /// No description provided for @passwordUpdated.
  ///
  /// In en, this message translates to:
  /// **'Password updated.'**
  String get passwordUpdated;

  /// No description provided for @switchUserTitle.
  ///
  /// In en, this message translates to:
  /// **'Switch user'**
  String get switchUserTitle;

  /// No description provided for @username.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get username;

  /// No description provided for @quickPin.
  ///
  /// In en, this message translates to:
  /// **'Quick PIN'**
  String get quickPin;

  /// No description provided for @switching.
  ///
  /// In en, this message translates to:
  /// **'Switching...'**
  String get switching;

  /// No description provided for @switchUser.
  ///
  /// In en, this message translates to:
  /// **'Switch user'**
  String get switchUser;

  /// No description provided for @incorrectPassword.
  ///
  /// In en, this message translates to:
  /// **'Incorrect password.'**
  String get incorrectPassword;

  /// No description provided for @incorrectUsernameOrPin.
  ///
  /// In en, this message translates to:
  /// **'Incorrect username or quick PIN.'**
  String get incorrectUsernameOrPin;

  /// No description provided for @sessionLocked.
  ///
  /// In en, this message translates to:
  /// **'Session locked'**
  String get sessionLocked;

  /// No description provided for @enterPasswordToContinue.
  ///
  /// In en, this message translates to:
  /// **'Enter your password to continue.'**
  String get enterPasswordToContinue;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @checking.
  ///
  /// In en, this message translates to:
  /// **'Checking...'**
  String get checking;

  /// No description provided for @unlock.
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get unlock;

  /// No description provided for @switchUserWithQuickPin.
  ///
  /// In en, this message translates to:
  /// **'Switch user with quick PIN'**
  String get switchUserWithQuickPin;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @salesPageSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Completed transactions for {branch}.'**
  String salesPageSubtitle(Object branch);

  /// No description provided for @salesTodayTransactions.
  ///
  /// In en, this message translates to:
  /// **'Today\'s transactions'**
  String get salesTodayTransactions;

  /// No description provided for @salesTodayRevenue.
  ///
  /// In en, this message translates to:
  /// **'Today\'s revenue'**
  String get salesTodayRevenue;

  /// No description provided for @salesSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search receipt, customer or cashier'**
  String get salesSearchHint;

  /// No description provided for @dateRange.
  ///
  /// In en, this message translates to:
  /// **'Date range'**
  String get dateRange;

  /// No description provided for @clearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get clearFilters;

  /// No description provided for @salesLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load sales'**
  String get salesLoadError;

  /// No description provided for @noSalesYet.
  ///
  /// In en, this message translates to:
  /// **'No sales yet'**
  String get noSalesYet;

  /// No description provided for @noMatchingSales.
  ///
  /// In en, this message translates to:
  /// **'No matching sales'**
  String get noMatchingSales;

  /// No description provided for @salesEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Completed sales appear here with receipt numbers.'**
  String get salesEmptyHint;

  /// No description provided for @filtersEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Try changing or clearing the selected filters.'**
  String get filtersEmptyHint;

  /// No description provided for @startSelling.
  ///
  /// In en, this message translates to:
  /// **'Start selling'**
  String get startSelling;

  /// No description provided for @receipt.
  ///
  /// In en, this message translates to:
  /// **'Receipt'**
  String get receipt;

  /// No description provided for @completed.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get completed;

  /// No description provided for @cashier.
  ///
  /// In en, this message translates to:
  /// **'Cashier'**
  String get cashier;

  /// No description provided for @openPos.
  ///
  /// In en, this message translates to:
  /// **'Open POS'**
  String get openPos;

  /// No description provided for @purchasesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Supplier orders and stock receiving.'**
  String get purchasesSubtitle;

  /// No description provided for @suppliers.
  ///
  /// In en, this message translates to:
  /// **'Suppliers'**
  String get suppliers;

  /// No description provided for @suppliersSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage supplier contacts and purchase history.'**
  String get suppliersSubtitle;

  /// No description provided for @addSupplier.
  ///
  /// In en, this message translates to:
  /// **'Add supplier'**
  String get addSupplier;

  /// No description provided for @searchSuppliers.
  ///
  /// In en, this message translates to:
  /// **'Search suppliers'**
  String get searchSuppliers;

  /// No description provided for @suppliersLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load suppliers'**
  String get suppliersLoadError;

  /// No description provided for @noSuppliersYet.
  ///
  /// In en, this message translates to:
  /// **'No suppliers yet'**
  String get noSuppliersYet;

  /// No description provided for @suppliersEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Add a supplier to start recording purchases.'**
  String get suppliersEmptyHint;

  /// No description provided for @editSupplier.
  ///
  /// In en, this message translates to:
  /// **'Edit supplier'**
  String get editSupplier;

  /// No description provided for @deactivateSupplier.
  ///
  /// In en, this message translates to:
  /// **'Deactivate supplier'**
  String get deactivateSupplier;

  /// No description provided for @reactivateSupplier.
  ///
  /// In en, this message translates to:
  /// **'Reactivate supplier'**
  String get reactivateSupplier;

  /// No description provided for @addSupplierTitle.
  ///
  /// In en, this message translates to:
  /// **'Add supplier'**
  String get addSupplierTitle;

  /// No description provided for @editSupplierTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit supplier'**
  String get editSupplierTitle;

  /// No description provided for @supplierName.
  ///
  /// In en, this message translates to:
  /// **'Supplier name'**
  String get supplierName;

  /// No description provided for @supplierContactPerson.
  ///
  /// In en, this message translates to:
  /// **'Contact person (optional)'**
  String get supplierContactPerson;

  /// No description provided for @supplierStatusInactive.
  ///
  /// In en, this message translates to:
  /// **'Inactive'**
  String get supplierStatusInactive;

  /// No description provided for @supplierDeactivateTitle.
  ///
  /// In en, this message translates to:
  /// **'Deactivate supplier?'**
  String get supplierDeactivateTitle;

  /// No description provided for @supplierReactivateTitle.
  ///
  /// In en, this message translates to:
  /// **'Reactivate supplier?'**
  String get supplierReactivateTitle;

  /// No description provided for @supplierDeactivateMessage.
  ///
  /// In en, this message translates to:
  /// **'This supplier will be hidden from new purchases. Existing purchase history will be kept.'**
  String get supplierDeactivateMessage;

  /// No description provided for @supplierReactivateMessage.
  ///
  /// In en, this message translates to:
  /// **'This supplier will be available for new purchases again.'**
  String get supplierReactivateMessage;

  /// No description provided for @supplierAddedMessage.
  ///
  /// In en, this message translates to:
  /// **'Supplier added.'**
  String get supplierAddedMessage;

  /// No description provided for @supplierUpdatedMessage.
  ///
  /// In en, this message translates to:
  /// **'Supplier updated.'**
  String get supplierUpdatedMessage;

  /// No description provided for @supplierDeactivatedMessage.
  ///
  /// In en, this message translates to:
  /// **'Supplier deactivated.'**
  String get supplierDeactivatedMessage;

  /// No description provided for @supplierReactivatedMessage.
  ///
  /// In en, this message translates to:
  /// **'Supplier reactivated.'**
  String get supplierReactivatedMessage;

  /// No description provided for @manageSuppliers.
  ///
  /// In en, this message translates to:
  /// **'Manage suppliers'**
  String get manageSuppliers;

  /// No description provided for @addSupplierBeforePurchase.
  ///
  /// In en, this message translates to:
  /// **'Add a supplier before creating a purchase.'**
  String get addSupplierBeforePurchase;

  /// No description provided for @supplierPurchaseSummary.
  ///
  /// In en, this message translates to:
  /// **'{purchases} purchases · total {total} · returned {returned} · balance {balance}'**
  String supplierPurchaseSummary(
      Object purchases, Object total, Object returned, Object balance);

  /// No description provided for @newPurchase.
  ///
  /// In en, this message translates to:
  /// **'New purchase'**
  String get newPurchase;

  /// No description provided for @purchasesLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load purchases'**
  String get purchasesLoadError;

  /// No description provided for @noPurchasesYet.
  ///
  /// In en, this message translates to:
  /// **'No purchases yet'**
  String get noPurchasesYet;

  /// No description provided for @purchasesEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Record a supplier purchase to receive stock into a branch.'**
  String get purchasesEmptyHint;

  /// No description provided for @number.
  ///
  /// In en, this message translates to:
  /// **'Number'**
  String get number;

  /// No description provided for @supplier.
  ///
  /// In en, this message translates to:
  /// **'Supplier'**
  String get supplier;

  /// No description provided for @received.
  ///
  /// In en, this message translates to:
  /// **'Received'**
  String get received;

  /// No description provided for @draft.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get draft;

  /// No description provided for @balance.
  ///
  /// In en, this message translates to:
  /// **'Balance'**
  String get balance;

  /// No description provided for @customersSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Contact details, orders and account history.'**
  String get customersSubtitle;

  /// No description provided for @newCustomer.
  ///
  /// In en, this message translates to:
  /// **'New customer'**
  String get newCustomer;

  /// No description provided for @customerSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search by name, phone or email'**
  String get customerSearchHint;

  /// No description provided for @customersLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load customers'**
  String get customersLoadError;

  /// No description provided for @noCustomersYet.
  ///
  /// In en, this message translates to:
  /// **'No customers yet'**
  String get noCustomersYet;

  /// No description provided for @customersEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Create a customer or record a walk-in sale.'**
  String get customersEmptyHint;

  /// No description provided for @customer.
  ///
  /// In en, this message translates to:
  /// **'Customer'**
  String get customer;

  /// No description provided for @phone.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get phone;

  /// No description provided for @orders.
  ///
  /// In en, this message translates to:
  /// **'Orders'**
  String get orders;

  /// No description provided for @active.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get active;

  /// No description provided for @inactive.
  ///
  /// In en, this message translates to:
  /// **'Inactive'**
  String get inactive;

  /// No description provided for @productsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Catalog, variants, SKUs and barcodes for {shop}.'**
  String productsSubtitle(Object shop);

  /// No description provided for @categoriesAndUnits.
  ///
  /// In en, this message translates to:
  /// **'Categories & units'**
  String get categoriesAndUnits;

  /// No description provided for @newProduct.
  ///
  /// In en, this message translates to:
  /// **'New product'**
  String get newProduct;

  /// No description provided for @productSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search by name, SKU or barcode'**
  String get productSearchHint;

  /// No description provided for @category.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get category;

  /// No description provided for @allCategories.
  ///
  /// In en, this message translates to:
  /// **'All categories'**
  String get allCategories;

  /// No description provided for @activeOnly.
  ///
  /// In en, this message translates to:
  /// **'Active only'**
  String get activeOnly;

  /// No description provided for @productsLoadErrorPage.
  ///
  /// In en, this message translates to:
  /// **'Could not load products'**
  String get productsLoadErrorPage;

  /// No description provided for @noProductsYetPage.
  ///
  /// In en, this message translates to:
  /// **'No products yet'**
  String get noProductsYetPage;

  /// No description provided for @noMatches.
  ///
  /// In en, this message translates to:
  /// **'No matches'**
  String get noMatches;

  /// No description provided for @productsEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Create your first product to start selling.'**
  String get productsEmptyHint;

  /// No description provided for @tryProductSearch.
  ///
  /// In en, this message translates to:
  /// **'Try a different name, SKU or barcode.'**
  String get tryProductSearch;

  /// No description provided for @product.
  ///
  /// In en, this message translates to:
  /// **'Product'**
  String get product;

  /// No description provided for @variants.
  ///
  /// In en, this message translates to:
  /// **'Variants'**
  String get variants;

  /// No description provided for @price.
  ///
  /// In en, this message translates to:
  /// **'Price'**
  String get price;

  /// No description provided for @cost.
  ///
  /// In en, this message translates to:
  /// **'Cost'**
  String get cost;

  /// No description provided for @status.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get status;

  /// No description provided for @simple.
  ///
  /// In en, this message translates to:
  /// **'Simple'**
  String get simple;

  /// No description provided for @inventorySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Stock by branch and sellable product variant. Every change is recorded.'**
  String get inventorySubtitle;

  /// No description provided for @movementHistory.
  ///
  /// In en, this message translates to:
  /// **'Movement history'**
  String get movementHistory;

  /// No description provided for @transfer.
  ///
  /// In en, this message translates to:
  /// **'Transfer'**
  String get transfer;

  /// No description provided for @adjustStock.
  ///
  /// In en, this message translates to:
  /// **'Adjust stock'**
  String get adjustStock;

  /// No description provided for @sellableVariants.
  ///
  /// In en, this message translates to:
  /// **'Sellable variants'**
  String get sellableVariants;

  /// No description provided for @unitsOnHand.
  ///
  /// In en, this message translates to:
  /// **'Units on hand'**
  String get unitsOnHand;

  /// No description provided for @lowStock.
  ///
  /// In en, this message translates to:
  /// **'Low stock'**
  String get lowStock;

  /// No description provided for @stockValueAtCost.
  ///
  /// In en, this message translates to:
  /// **'Stock value at cost'**
  String get stockValueAtCost;

  /// No description provided for @branch.
  ///
  /// In en, this message translates to:
  /// **'Branch'**
  String get branch;

  /// No description provided for @inventorySearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search by product, variant, SKU or barcode'**
  String get inventorySearchHint;

  /// No description provided for @lowStockOnly.
  ///
  /// In en, this message translates to:
  /// **'Low stock only'**
  String get lowStockOnly;

  /// No description provided for @inventoryLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load inventory'**
  String get inventoryLoadError;

  /// No description provided for @noInventoryItems.
  ///
  /// In en, this message translates to:
  /// **'No inventory items'**
  String get noInventoryItems;

  /// No description provided for @inventoryEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Create active products first. New variants begin with zero stock.'**
  String get inventoryEmptyHint;

  /// No description provided for @tryInventorySearch.
  ///
  /// In en, this message translates to:
  /// **'Try another product name, SKU or barcode.'**
  String get tryInventorySearch;

  /// No description provided for @recordOpeningStock.
  ///
  /// In en, this message translates to:
  /// **'Record opening stock'**
  String get recordOpeningStock;

  /// No description provided for @productVariant.
  ///
  /// In en, this message translates to:
  /// **'Product / variant'**
  String get productVariant;

  /// No description provided for @onHand.
  ///
  /// In en, this message translates to:
  /// **'On hand'**
  String get onHand;

  /// No description provided for @lowStockLevel.
  ///
  /// In en, this message translates to:
  /// **'Low-stock level'**
  String get lowStockLevel;

  /// No description provided for @stockValue.
  ///
  /// In en, this message translates to:
  /// **'Stock value'**
  String get stockValue;

  /// No description provided for @adjustThisItem.
  ///
  /// In en, this message translates to:
  /// **'Adjust this item'**
  String get adjustThisItem;

  /// No description provided for @outOfStock.
  ///
  /// In en, this message translates to:
  /// **'Out of stock'**
  String get outOfStock;

  /// No description provided for @inStock.
  ///
  /// In en, this message translates to:
  /// **'In stock'**
  String get inStock;

  /// No description provided for @ordersSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Facebook, Messenger, phone and other recorded orders.'**
  String get ordersSubtitle;

  /// No description provided for @newOrder.
  ///
  /// In en, this message translates to:
  /// **'New order'**
  String get newOrder;

  /// No description provided for @ordersLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load orders'**
  String get ordersLoadError;

  /// No description provided for @noOrdersYet.
  ///
  /// In en, this message translates to:
  /// **'No orders yet'**
  String get noOrdersYet;

  /// No description provided for @ordersEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Record an order from Facebook, Messenger or phone.'**
  String get ordersEmptyHint;

  /// No description provided for @order.
  ///
  /// In en, this message translates to:
  /// **'Order'**
  String get order;

  /// No description provided for @source.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get source;

  /// No description provided for @payment.
  ///
  /// In en, this message translates to:
  /// **'Payment'**
  String get payment;

  /// No description provided for @deliveriesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Shipments created from recorded orders.'**
  String get deliveriesSubtitle;

  /// No description provided for @deliveriesLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load deliveries'**
  String get deliveriesLoadError;

  /// No description provided for @noDeliveriesYet.
  ///
  /// In en, this message translates to:
  /// **'No deliveries yet'**
  String get noDeliveriesYet;

  /// No description provided for @deliveriesEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Open an order with a delivery address to create one.'**
  String get deliveriesEmptyHint;

  /// No description provided for @delivery.
  ///
  /// In en, this message translates to:
  /// **'Delivery'**
  String get delivery;

  /// No description provided for @recipient.
  ///
  /// In en, this message translates to:
  /// **'Recipient'**
  String get recipient;

  /// No description provided for @courier.
  ///
  /// In en, this message translates to:
  /// **'Courier'**
  String get courier;

  /// No description provided for @returnItems.
  ///
  /// In en, this message translates to:
  /// **'Return items'**
  String get returnItems;

  /// No description provided for @returnSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Refund and optionally restock returned goods.'**
  String get returnSubtitle;

  /// No description provided for @backToReceipt.
  ///
  /// In en, this message translates to:
  /// **'Back to receipt'**
  String get backToReceipt;

  /// No description provided for @saleLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load sale'**
  String get saleLoadError;

  /// No description provided for @saleNotFound.
  ///
  /// In en, this message translates to:
  /// **'Sale not found'**
  String get saleNotFound;

  /// No description provided for @saleNotFoundHint.
  ///
  /// In en, this message translates to:
  /// **'This sale does not belong to the active business.'**
  String get saleNotFoundHint;

  /// No description provided for @nothingToReturn.
  ///
  /// In en, this message translates to:
  /// **'Nothing left to return'**
  String get nothingToReturn;

  /// No description provided for @alreadyReturnedHint.
  ///
  /// In en, this message translates to:
  /// **'All items on this sale have already been returned.'**
  String get alreadyReturnedHint;

  /// No description provided for @returnReason.
  ///
  /// In en, this message translates to:
  /// **'Return reason'**
  String get returnReason;

  /// No description provided for @processing.
  ///
  /// In en, this message translates to:
  /// **'Processing...'**
  String get processing;

  /// No description provided for @completeReturn.
  ///
  /// In en, this message translates to:
  /// **'Complete return'**
  String get completeReturn;

  /// No description provided for @tooManyToReturn.
  ///
  /// In en, this message translates to:
  /// **'Too many {product} to return.'**
  String tooManyToReturn(Object product);

  /// No description provided for @selectItemsToReturn.
  ///
  /// In en, this message translates to:
  /// **'Select at least one item to return.'**
  String get selectItemsToReturn;

  /// No description provided for @refundedAmount.
  ///
  /// In en, this message translates to:
  /// **'Refunded {amount} ({number}).'**
  String refundedAmount(Object amount, Object number);

  /// No description provided for @accountingLedger.
  ///
  /// In en, this message translates to:
  /// **'Accounting ledger'**
  String get accountingLedger;

  /// No description provided for @accountingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Double-entry monthly ledger derived from real transactions.'**
  String get accountingSubtitle;

  /// No description provided for @monthlyAccountTotals.
  ///
  /// In en, this message translates to:
  /// **'Monthly account totals'**
  String get monthlyAccountTotals;

  /// No description provided for @summaryLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load summary: {error}'**
  String summaryLoadError(Object error);

  /// No description provided for @selectBusiness.
  ///
  /// In en, this message translates to:
  /// **'Select a business.'**
  String get selectBusiness;

  /// No description provided for @debitsCredits.
  ///
  /// In en, this message translates to:
  /// **'Debits {debits} · Credits {credits}'**
  String debitsCredits(Object credits, Object debits);

  /// No description provided for @checkingMonthStatus.
  ///
  /// In en, this message translates to:
  /// **'Checking month status…'**
  String get checkingMonthStatus;

  /// No description provided for @checkMonthError.
  ///
  /// In en, this message translates to:
  /// **'Could not check month status: {error}'**
  String checkMonthError(Object error);

  /// No description provided for @monthClosed.
  ///
  /// In en, this message translates to:
  /// **'This month is closed.'**
  String get monthClosed;

  /// No description provided for @reopenMonth.
  ///
  /// In en, this message translates to:
  /// **'Reopen this month'**
  String get reopenMonth;

  /// No description provided for @closeMonth.
  ///
  /// In en, this message translates to:
  /// **'Close this month'**
  String get closeMonth;

  /// No description provided for @journal.
  ///
  /// In en, this message translates to:
  /// **'Journal'**
  String get journal;

  /// No description provided for @journalLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load journal: {error}'**
  String journalLoadError(Object error);

  /// No description provided for @noAccountingEntries.
  ///
  /// In en, this message translates to:
  /// **'No accounting entries for this month.'**
  String get noAccountingEntries;

  /// No description provided for @expensesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Branch expenses and cash outflows.'**
  String get expensesSubtitle;

  /// No description provided for @recordExpense.
  ///
  /// In en, this message translates to:
  /// **'Record expense'**
  String get recordExpense;

  /// No description provided for @expensesLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load expenses'**
  String get expensesLoadError;

  /// No description provided for @noExpensesYet.
  ///
  /// In en, this message translates to:
  /// **'No expenses yet'**
  String get noExpensesYet;

  /// No description provided for @expensesEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Record rent, utilities and other operating costs.'**
  String get expensesEmptyHint;

  /// No description provided for @date.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get date;

  /// No description provided for @description.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get description;

  /// No description provided for @method.
  ///
  /// In en, this message translates to:
  /// **'Method'**
  String get method;

  /// No description provided for @amount.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get amount;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @expenseRecorded.
  ///
  /// In en, this message translates to:
  /// **'Expense recorded.'**
  String get expenseRecorded;

  /// No description provided for @accessDeniedTitle.
  ///
  /// In en, this message translates to:
  /// **'Access not available'**
  String get accessDeniedTitle;

  /// No description provided for @accessDeniedDescription.
  ///
  /// In en, this message translates to:
  /// **'Your current role does not have permission to open this page. Ask your administrator to grant the required access.'**
  String get accessDeniedDescription;

  /// No description provided for @backToDashboard.
  ///
  /// In en, this message translates to:
  /// **'Back to dashboard'**
  String get backToDashboard;

  /// No description provided for @reportsTitle.
  ///
  /// In en, this message translates to:
  /// **'Reports & accounting'**
  String get reportsTitle;

  /// No description provided for @reportsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Revenue, profit, cash flow and inventory value from real transactions.'**
  String get reportsSubtitle;

  /// No description provided for @exportCsv.
  ///
  /// In en, this message translates to:
  /// **'Export CSV'**
  String get exportCsv;

  /// No description provided for @netRevenue.
  ///
  /// In en, this message translates to:
  /// **'Net revenue'**
  String get netRevenue;

  /// No description provided for @transactions.
  ///
  /// In en, this message translates to:
  /// **'Transactions'**
  String get transactions;

  /// No description provided for @returns.
  ///
  /// In en, this message translates to:
  /// **'Returns'**
  String get returns;

  /// No description provided for @profitReportsAccessDenied.
  ///
  /// In en, this message translates to:
  /// **'Profit and COGS details are hidden because your role does not include permission to view profit reports. Ask an administrator to grant access.'**
  String get profitReportsAccessDenied;

  /// No description provided for @costPricesAccessDenied.
  ///
  /// In en, this message translates to:
  /// **'Inventory cost details are hidden because your role does not include permission to view cost prices. Ask an administrator to grant access.'**
  String get costPricesAccessDenied;

  /// No description provided for @cogs.
  ///
  /// In en, this message translates to:
  /// **'COGS'**
  String get cogs;

  /// No description provided for @grossProfit.
  ///
  /// In en, this message translates to:
  /// **'Gross profit'**
  String get grossProfit;

  /// No description provided for @netProfit.
  ///
  /// In en, this message translates to:
  /// **'Net profit'**
  String get netProfit;

  /// No description provided for @dailySales.
  ///
  /// In en, this message translates to:
  /// **'Daily sales'**
  String get dailySales;

  /// No description provided for @noSalesInPeriod.
  ///
  /// In en, this message translates to:
  /// **'No sales in this period.'**
  String get noSalesInPeriod;

  /// No description provided for @topProducts.
  ///
  /// In en, this message translates to:
  /// **'Top products'**
  String get topProducts;

  /// No description provided for @topProductNetUnits.
  ///
  /// In en, this message translates to:
  /// **'Net units: {count} · SKU {sku}'**
  String topProductNetUnits(Object count, Object sku);

  /// No description provided for @expensesByCategory.
  ///
  /// In en, this message translates to:
  /// **'Expenses by category'**
  String get expensesByCategory;

  /// No description provided for @cashFlow.
  ///
  /// In en, this message translates to:
  /// **'Cash flow'**
  String get cashFlow;

  /// No description provided for @branchesTitle.
  ///
  /// In en, this message translates to:
  /// **'Branches'**
  String get branchesTitle;

  /// No description provided for @branchesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Create locations and control which branches employees can use.'**
  String get branchesSubtitle;

  /// No description provided for @addBranch.
  ///
  /// In en, this message translates to:
  /// **'Add branch'**
  String get addBranch;

  /// No description provided for @businessLocations.
  ///
  /// In en, this message translates to:
  /// **'Business locations'**
  String get businessLocations;

  /// No description provided for @branchesLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load branches'**
  String get branchesLoadError;

  /// No description provided for @noBranches.
  ///
  /// In en, this message translates to:
  /// **'No branches'**
  String get noBranches;

  /// No description provided for @createFirstLocation.
  ///
  /// In en, this message translates to:
  /// **'Create the first business location.'**
  String get createFirstLocation;

  /// No description provided for @employeeAccess.
  ///
  /// In en, this message translates to:
  /// **'Employee access'**
  String get employeeAccess;

  /// No description provided for @employeeBranchAccessHint.
  ///
  /// In en, this message translates to:
  /// **'Employees can see and operate only in their assigned branches. Owners always have access to every branch.'**
  String get employeeBranchAccessHint;

  /// No description provided for @employeesLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load employees'**
  String get employeesLoadError;

  /// No description provided for @renameBranch.
  ///
  /// In en, this message translates to:
  /// **'Rename branch'**
  String get renameBranch;

  /// No description provided for @branchName.
  ///
  /// In en, this message translates to:
  /// **'Branch name'**
  String get branchName;

  /// No description provided for @branchNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Branch name is required.'**
  String get branchNameRequired;

  /// No description provided for @branchCreated.
  ///
  /// In en, this message translates to:
  /// **'Branch created.'**
  String get branchCreated;

  /// No description provided for @branchRenamed.
  ///
  /// In en, this message translates to:
  /// **'Branch renamed.'**
  String get branchRenamed;

  /// No description provided for @maintenanceSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Printer setup, database backup and cloud readiness.'**
  String get maintenanceSubtitle;

  /// No description provided for @backupRestore.
  ///
  /// In en, this message translates to:
  /// **'Database backup and restore'**
  String get backupRestore;

  /// No description provided for @backupDescription.
  ///
  /// In en, this message translates to:
  /// **'A backup is a consistent SQLite snapshot. Restoring first creates a safety backup of the current database.'**
  String get backupDescription;

  /// No description provided for @checkingBackup.
  ///
  /// In en, this message translates to:
  /// **'Checking automatic backup status...'**
  String get checkingBackup;

  /// No description provided for @backupStatusUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Automatic backup status unavailable: {error}'**
  String backupStatusUnavailable(Object error);

  /// No description provided for @noRecentBackup.
  ///
  /// In en, this message translates to:
  /// **'Warning: no recent automatic database backup is available.'**
  String get noRecentBackup;

  /// No description provided for @lastAutomaticBackup.
  ///
  /// In en, this message translates to:
  /// **'Last automatic backup: {date}'**
  String lastAutomaticBackup(Object date);

  /// No description provided for @createBackup.
  ///
  /// In en, this message translates to:
  /// **'Create backup'**
  String get createBackup;

  /// No description provided for @restoreBackup.
  ///
  /// In en, this message translates to:
  /// **'Restore backup'**
  String get restoreBackup;

  /// No description provided for @cloudReadiness.
  ///
  /// In en, this message translates to:
  /// **'Cloud readiness'**
  String get cloudReadiness;

  /// No description provided for @loadingDeviceIdentity.
  ///
  /// In en, this message translates to:
  /// **'Loading device identity...'**
  String get loadingDeviceIdentity;

  /// No description provided for @deviceIdentityError.
  ///
  /// In en, this message translates to:
  /// **'Device identity error: {error}'**
  String deviceIdentityError(Object error);

  /// No description provided for @deviceId.
  ///
  /// In en, this message translates to:
  /// **'Device ID: {id}'**
  String deviceId(Object id);

  /// No description provided for @loadingSyncQueue.
  ///
  /// In en, this message translates to:
  /// **'Loading sync queue...'**
  String get loadingSyncQueue;

  /// No description provided for @syncQueueError.
  ///
  /// In en, this message translates to:
  /// **'Sync queue error: {error}'**
  String syncQueueError(Object error);

  /// No description provided for @pendingSyncChanges.
  ///
  /// In en, this message translates to:
  /// **'Pending sync changes: {count}'**
  String pendingSyncChanges(Object count);

  /// No description provided for @shopInfoTitle.
  ///
  /// In en, this message translates to:
  /// **'Shop information'**
  String get shopInfoTitle;

  /// No description provided for @shopInfoSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Business identity, contact details, currency, tax and discount defaults.'**
  String get shopInfoSubtitle;

  /// No description provided for @saving.
  ///
  /// In en, this message translates to:
  /// **'Saving...'**
  String get saving;

  /// No description provided for @shopDetails.
  ///
  /// In en, this message translates to:
  /// **'Shop details'**
  String get shopDetails;

  /// No description provided for @shopName.
  ///
  /// In en, this message translates to:
  /// **'Shop name'**
  String get shopName;

  /// No description provided for @shopType.
  ///
  /// In en, this message translates to:
  /// **'Shop type'**
  String get shopType;

  /// No description provided for @currency.
  ///
  /// In en, this message translates to:
  /// **'Currency'**
  String get currency;

  /// No description provided for @taxPercentage.
  ///
  /// In en, this message translates to:
  /// **'Tax percentage'**
  String get taxPercentage;

  /// No description provided for @address.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get address;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @discountDefaults.
  ///
  /// In en, this message translates to:
  /// **'Discount defaults'**
  String get discountDefaults;

  /// No description provided for @enableShopDiscount.
  ///
  /// In en, this message translates to:
  /// **'Enable shop discount'**
  String get enableShopDiscount;

  /// No description provided for @discountType.
  ///
  /// In en, this message translates to:
  /// **'Discount type'**
  String get discountType;

  /// No description provided for @discountPercentage.
  ///
  /// In en, this message translates to:
  /// **'Discount percentage'**
  String get discountPercentage;

  /// No description provided for @discountValue.
  ///
  /// In en, this message translates to:
  /// **'Discount value'**
  String get discountValue;

  /// No description provided for @shopLogo.
  ///
  /// In en, this message translates to:
  /// **'Shop logo'**
  String get shopLogo;

  /// No description provided for @chooseLogo.
  ///
  /// In en, this message translates to:
  /// **'Choose logo'**
  String get chooseLogo;

  /// No description provided for @removeLogo.
  ///
  /// In en, this message translates to:
  /// **'Remove logo'**
  String get removeLogo;

  /// No description provided for @shopInformationLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load shop information'**
  String get shopInformationLoadError;

  /// No description provided for @shopNotFound.
  ///
  /// In en, this message translates to:
  /// **'Shop not found'**
  String get shopNotFound;

  /// No description provided for @selectBusinessToEditShop.
  ///
  /// In en, this message translates to:
  /// **'Select a business before editing shop information.'**
  String get selectBusinessToEditShop;

  /// No description provided for @shopNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Shop name is required.'**
  String get shopNameRequired;

  /// No description provided for @taxRangeError.
  ///
  /// In en, this message translates to:
  /// **'Tax percentage must be between 0 and 100.'**
  String get taxRangeError;

  /// No description provided for @validDiscountError.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid discount value.'**
  String get validDiscountError;

  /// No description provided for @shopInformationSaved.
  ///
  /// In en, this message translates to:
  /// **'Shop information saved.'**
  String get shopInformationSaved;

  /// No description provided for @shopLogoUpdated.
  ///
  /// In en, this message translates to:
  /// **'Shop logo updated.'**
  String get shopLogoUpdated;

  /// No description provided for @shopLogoRemoved.
  ///
  /// In en, this message translates to:
  /// **'Shop logo removed.'**
  String get shopLogoRemoved;

  /// No description provided for @languageAndAppInfo.
  ///
  /// In en, this message translates to:
  /// **'Language & app info'**
  String get languageAndAppInfo;

  /// No description provided for @total.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get total;

  /// No description provided for @items.
  ///
  /// In en, this message translates to:
  /// **'Items'**
  String get items;

  /// No description provided for @closeAccountingMonthPrompt.
  ///
  /// In en, this message translates to:
  /// **'Close accounting month?'**
  String get closeAccountingMonthPrompt;

  /// No description provided for @confirmMonthClose.
  ///
  /// In en, this message translates to:
  /// **'Type {month} to confirm. The current month cannot be closed.'**
  String confirmMonthClose(Object month);

  /// No description provided for @month.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get month;

  /// No description provided for @monthClosedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Month closed successfully.'**
  String get monthClosedSuccessfully;

  /// No description provided for @reopenAccountingMonthPrompt.
  ///
  /// In en, this message translates to:
  /// **'Reopen accounting month?'**
  String get reopenAccountingMonthPrompt;

  /// No description provided for @reopenMonthConfirm.
  ///
  /// In en, this message translates to:
  /// **'Reopen {month} to allow transactions to be recorded in this period?'**
  String reopenMonthConfirm(Object month);

  /// No description provided for @reopenMonthSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Month reopened successfully.'**
  String get reopenMonthSuccessfully;

  /// No description provided for @createExpenseCategory.
  ///
  /// In en, this message translates to:
  /// **'Create expense category'**
  String get createExpenseCategory;

  /// No description provided for @categoryName.
  ///
  /// In en, this message translates to:
  /// **'Category name'**
  String get categoryName;

  /// No description provided for @create.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get create;

  /// No description provided for @mainBranch.
  ///
  /// In en, this message translates to:
  /// **'Main'**
  String get mainBranch;

  /// No description provided for @branchClosed.
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get branchClosed;

  /// No description provided for @assignedEmployees.
  ///
  /// In en, this message translates to:
  /// **'{count} assigned employees'**
  String assignedEmployees(Object count);

  /// No description provided for @stockUnitsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} stock units'**
  String stockUnitsCount(Object count);

  /// No description provided for @rename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get rename;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @reopen.
  ///
  /// In en, this message translates to:
  /// **'Reopen'**
  String get reopen;

  /// No description provided for @branchClosePrompt.
  ///
  /// In en, this message translates to:
  /// **'Close branch?'**
  String get branchClosePrompt;

  /// No description provided for @branchCloseWarning.
  ///
  /// In en, this message translates to:
  /// **'Employees will no longer be able to use this branch. The branch must hold no stock.'**
  String get branchCloseWarning;

  /// No description provided for @branchReopened.
  ///
  /// In en, this message translates to:
  /// **'Branch reopened.'**
  String get branchReopened;

  /// No description provided for @branchClosedNotice.
  ///
  /// In en, this message translates to:
  /// **'Branch closed.'**
  String get branchClosedNotice;

  /// No description provided for @noEmployees.
  ///
  /// In en, this message translates to:
  /// **'No employees'**
  String get noEmployees;

  /// No description provided for @employeesEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Employee accounts will appear here after they are created.'**
  String get employeesEmptyHint;

  /// No description provided for @employee.
  ///
  /// In en, this message translates to:
  /// **'Employee'**
  String get employee;

  /// No description provided for @ownerAllBranches.
  ///
  /// In en, this message translates to:
  /// **'Owner · all branches'**
  String get ownerAllBranches;

  /// No description provided for @deactivated.
  ///
  /// In en, this message translates to:
  /// **'Deactivated'**
  String get deactivated;

  /// No description provided for @reportDateRange.
  ///
  /// In en, this message translates to:
  /// **'{start} to {end}'**
  String reportDateRange(Object end, Object start);

  /// No description provided for @cogsAbbrev.
  ///
  /// In en, this message translates to:
  /// **'COGS'**
  String get cogsAbbrev;

  /// No description provided for @inflows.
  ///
  /// In en, this message translates to:
  /// **'Inflows'**
  String get inflows;

  /// No description provided for @outflows.
  ///
  /// In en, this message translates to:
  /// **'Outflows'**
  String get outflows;

  /// No description provided for @net.
  ///
  /// In en, this message translates to:
  /// **'Net'**
  String get net;

  /// No description provided for @inventoryValuation.
  ///
  /// In en, this message translates to:
  /// **'Inventory valuation · {branch}'**
  String inventoryValuation(Object branch);

  /// No description provided for @branchPerformance.
  ///
  /// In en, this message translates to:
  /// **'Branch performance'**
  String get branchPerformance;

  /// No description provided for @transactionsAndExpenses.
  ///
  /// In en, this message translates to:
  /// **'{count} transactions · expenses {amount}'**
  String transactionsAndExpenses(Object amount, Object count);

  /// No description provided for @reportLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load report: {error}'**
  String reportLoadError(Object error);

  /// No description provided for @reportExported.
  ///
  /// In en, this message translates to:
  /// **'Report exported to {path}'**
  String reportExported(Object path);

  /// No description provided for @reportExportError.
  ///
  /// In en, this message translates to:
  /// **'Could not export report: {error}'**
  String reportExportError(Object error);

  /// No description provided for @discountValueError.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid discount value.'**
  String get discountValueError;

  /// No description provided for @shopInformationSavedNotice.
  ///
  /// In en, this message translates to:
  /// **'Shop information saved.'**
  String get shopInformationSavedNotice;

  /// No description provided for @backupCreatedAt.
  ///
  /// In en, this message translates to:
  /// **'Backup created at {path}'**
  String backupCreatedAt(Object path);

  /// No description provided for @backupCreateError.
  ///
  /// In en, this message translates to:
  /// **'Could not create backup: {error}'**
  String backupCreateError(Object error);

  /// No description provided for @restoreDatabasePrompt.
  ///
  /// In en, this message translates to:
  /// **'Restore database?'**
  String get restoreDatabasePrompt;

  /// No description provided for @restoreDatabaseWarning.
  ///
  /// In en, this message translates to:
  /// **'This replaces the current local database. ZayMax will create and keep a safety backup before restoring. Type RESTORE to confirm.'**
  String get restoreDatabaseWarning;

  /// No description provided for @saveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get saveChanges;

  /// No description provided for @returnableQuantityAndPrice.
  ///
  /// In en, this message translates to:
  /// **'{quantity} returnable · {price} each'**
  String returnableQuantityAndPrice(Object price, Object quantity);

  /// No description provided for @quantity.
  ///
  /// In en, this message translates to:
  /// **'Qty'**
  String get quantity;

  /// No description provided for @restock.
  ///
  /// In en, this message translates to:
  /// **'Restock'**
  String get restock;

  /// No description provided for @images.
  ///
  /// In en, this message translates to:
  /// **'Images'**
  String get images;

  /// No description provided for @backupDone.
  ///
  /// In en, this message translates to:
  /// **'Backup created.'**
  String get backupDone;

  /// No description provided for @restoreDone.
  ///
  /// In en, this message translates to:
  /// **'Database restored.'**
  String get restoreDone;

  /// No description provided for @printerConfiguration.
  ///
  /// In en, this message translates to:
  /// **'Printer configuration'**
  String get printerConfiguration;

  /// No description provided for @typeRestoreToContinue.
  ///
  /// In en, this message translates to:
  /// **'Type RESTORE to continue'**
  String get typeRestoreToContinue;

  /// No description provided for @restoreDatabaseError.
  ///
  /// In en, this message translates to:
  /// **'Could not restore database: {error}'**
  String restoreDatabaseError(Object error);

  /// No description provided for @thisBranch.
  ///
  /// In en, this message translates to:
  /// **'this branch'**
  String get thisBranch;

  /// No description provided for @yourShop.
  ///
  /// In en, this message translates to:
  /// **'your shop'**
  String get yourShop;

  /// No description provided for @pageNumber.
  ///
  /// In en, this message translates to:
  /// **'Page {page}'**
  String pageNumber(Object page);

  /// No description provided for @previousPage.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get previousPage;

  /// No description provided for @nextPage.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get nextPage;

  /// No description provided for @receiptTitle.
  ///
  /// In en, this message translates to:
  /// **'Receipt'**
  String get receiptTitle;

  /// No description provided for @storedSaleRecord.
  ///
  /// In en, this message translates to:
  /// **'Stored sale record.'**
  String get storedSaleRecord;

  /// No description provided for @allSales.
  ///
  /// In en, this message translates to:
  /// **'All sales'**
  String get allSales;

  /// No description provided for @printReceipt.
  ///
  /// In en, this message translates to:
  /// **'Print receipt'**
  String get printReceipt;

  /// No description provided for @receiptLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load the receipt'**
  String get receiptLoadError;

  /// No description provided for @receiptNotInBusiness.
  ///
  /// In en, this message translates to:
  /// **'This sale does not belong to the active business.'**
  String get receiptNotInBusiness;

  /// No description provided for @receiptSentToPrinter.
  ///
  /// In en, this message translates to:
  /// **'Receipt sent to printer.'**
  String get receiptSentToPrinter;

  /// No description provided for @printingCancelled.
  ///
  /// In en, this message translates to:
  /// **'Printing cancelled.'**
  String get printingCancelled;

  /// No description provided for @printing.
  ///
  /// In en, this message translates to:
  /// **'Printing...'**
  String get printing;

  /// No description provided for @print.
  ///
  /// In en, this message translates to:
  /// **'Print'**
  String get print;

  /// No description provided for @couldNotPrintReceipt.
  ///
  /// In en, this message translates to:
  /// **'Could not print receipt: {error}'**
  String couldNotPrintReceipt(Object error);

  /// No description provided for @receiptPreviewNotReady.
  ///
  /// In en, this message translates to:
  /// **'The receipt preview is not ready to print.'**
  String get receiptPreviewNotReady;

  /// No description provided for @couldNotEncodeReceiptPreview.
  ///
  /// In en, this message translates to:
  /// **'Could not encode the receipt preview.'**
  String get couldNotEncodeReceiptPreview;

  /// No description provided for @walkIn.
  ///
  /// In en, this message translates to:
  /// **'Walk-in'**
  String get walkIn;

  /// No description provided for @subtotal.
  ///
  /// In en, this message translates to:
  /// **'Subtotal'**
  String get subtotal;

  /// No description provided for @discount.
  ///
  /// In en, this message translates to:
  /// **'Discount'**
  String get discount;

  /// No description provided for @tax.
  ///
  /// In en, this message translates to:
  /// **'Tax'**
  String get tax;

  /// No description provided for @paid.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get paid;

  /// No description provided for @onAccount.
  ///
  /// In en, this message translates to:
  /// **'On account'**
  String get onAccount;

  /// No description provided for @change.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get change;

  /// No description provided for @notePrefix.
  ///
  /// In en, this message translates to:
  /// **'Note: {note}'**
  String notePrefix(Object note);

  /// No description provided for @thankYouForPurchase.
  ///
  /// In en, this message translates to:
  /// **'Thank you for your purchase'**
  String get thankYouForPurchase;

  /// No description provided for @navCashShift.
  ///
  /// In en, this message translates to:
  /// **'Cash Shift'**
  String get navCashShift;

  /// No description provided for @navSystemSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSystemSettings;

  /// No description provided for @navAuditLogs.
  ///
  /// In en, this message translates to:
  /// **'Audit Logs'**
  String get navAuditLogs;

  /// No description provided for @cashShiftTitle.
  ///
  /// In en, this message translates to:
  /// **'Cash shift'**
  String get cashShiftTitle;

  /// No description provided for @cashShiftSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage your cash drawer and review shift history.'**
  String get cashShiftSubtitle;

  /// No description provided for @systemSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'System settings'**
  String get systemSettingsTitle;

  /// No description provided for @systemSettingsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Configure cash operations, discounts, backup, and security.'**
  String get systemSettingsSubtitle;

  /// No description provided for @auditLogsTitle.
  ///
  /// In en, this message translates to:
  /// **'Audit logs'**
  String get auditLogsTitle;

  /// No description provided for @auditLogsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Review important changes made in this business.'**
  String get auditLogsSubtitle;

  /// No description provided for @shiftOpenChip.
  ///
  /// In en, this message translates to:
  /// **'Shift open · {time}'**
  String shiftOpenChip(Object time);

  /// No description provided for @shiftOpenWarning.
  ///
  /// In en, this message translates to:
  /// **'This shift has been open for more than 12 hours.'**
  String get shiftOpenWarning;

  /// No description provided for @voidSaleAction.
  ///
  /// In en, this message translates to:
  /// **'Void sale'**
  String get voidSaleAction;

  /// No description provided for @voidSaleReasonRequired.
  ///
  /// In en, this message translates to:
  /// **'Reason (required)'**
  String get voidSaleReasonRequired;

  /// No description provided for @saleVoidedNotice.
  ///
  /// In en, this message translates to:
  /// **'Sale voided.'**
  String get saleVoidedNotice;

  /// No description provided for @voidedSaleBanner.
  ///
  /// In en, this message translates to:
  /// **'VOIDED'**
  String get voidedSaleBanner;

  /// No description provided for @navPromotions.
  ///
  /// In en, this message translates to:
  /// **'Promotions'**
  String get navPromotions;

  /// No description provided for @navPriceLists.
  ///
  /// In en, this message translates to:
  /// **'Price Lists'**
  String get navPriceLists;

  /// No description provided for @navStockCounts.
  ///
  /// In en, this message translates to:
  /// **'Stock Counts'**
  String get navStockCounts;

  /// No description provided for @backupStatusTitle.
  ///
  /// In en, this message translates to:
  /// **'Backup status'**
  String get backupStatusTitle;

  /// No description provided for @backupEnabledLabel.
  ///
  /// In en, this message translates to:
  /// **'Automatic backups'**
  String get backupEnabledLabel;

  /// No description provided for @backupEnabledHelp.
  ///
  /// In en, this message translates to:
  /// **'Create backups automatically on the schedule below.'**
  String get backupEnabledHelp;

  /// No description provided for @backupLastSuccess.
  ///
  /// In en, this message translates to:
  /// **'Last success: {date}'**
  String backupLastSuccess(Object date);

  /// No description provided for @backupLastAttempt.
  ///
  /// In en, this message translates to:
  /// **'Last attempt: {date}'**
  String backupLastAttempt(Object date);

  /// No description provided for @backupNever.
  ///
  /// In en, this message translates to:
  /// **'Never'**
  String get backupNever;

  /// No description provided for @backupLastError.
  ///
  /// In en, this message translates to:
  /// **'Last error: {error}'**
  String backupLastError(Object error);

  /// No description provided for @backupNextDue.
  ///
  /// In en, this message translates to:
  /// **'Next due: {date}'**
  String backupNextDue(Object date);

  /// No description provided for @backupNotScheduled.
  ///
  /// In en, this message translates to:
  /// **'Not scheduled (automatic backups are paused).'**
  String get backupNotScheduled;

  /// No description provided for @backupPassphraseMissingError.
  ///
  /// In en, this message translates to:
  /// **'Encrypted backup is enabled but no passphrase is set.'**
  String get backupPassphraseMissingError;

  /// No description provided for @backupRunNow.
  ///
  /// In en, this message translates to:
  /// **'Run now'**
  String get backupRunNow;

  /// No description provided for @backupRunNowRunning.
  ///
  /// In en, this message translates to:
  /// **'Running backup...'**
  String get backupRunNowRunning;

  /// No description provided for @backupRunNowSuccess.
  ///
  /// In en, this message translates to:
  /// **'Backup created: {path}'**
  String backupRunNowSuccess(Object path);

  /// No description provided for @backupRunNowFailed.
  ///
  /// In en, this message translates to:
  /// **'Backup failed: {error}'**
  String backupRunNowFailed(Object error);

  /// No description provided for @backupScheduleTitle.
  ///
  /// In en, this message translates to:
  /// **'Backup schedule'**
  String get backupScheduleTitle;

  /// No description provided for @backupFrequencyLabel.
  ///
  /// In en, this message translates to:
  /// **'Frequency'**
  String get backupFrequencyLabel;

  /// No description provided for @backupFrequencyDaily.
  ///
  /// In en, this message translates to:
  /// **'Daily'**
  String get backupFrequencyDaily;

  /// No description provided for @backupFrequencyWeekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get backupFrequencyWeekly;

  /// No description provided for @backupFrequencyMonthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get backupFrequencyMonthly;

  /// No description provided for @backupTimeLabel.
  ///
  /// In en, this message translates to:
  /// **'Time of day (HH:mm)'**
  String get backupTimeLabel;

  /// No description provided for @backupRetentionLabel.
  ///
  /// In en, this message translates to:
  /// **'Retention (automatic backups)'**
  String get backupRetentionLabel;

  /// No description provided for @backupDestinationLabel.
  ///
  /// In en, this message translates to:
  /// **'Destination folder'**
  String get backupDestinationLabel;

  /// No description provided for @backupDestinationDefault.
  ///
  /// In en, this message translates to:
  /// **'Default app backups folder'**
  String get backupDestinationDefault;

  /// No description provided for @backupDestinationChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose folder'**
  String get backupDestinationChoose;

  /// No description provided for @backupDestinationClear.
  ///
  /// In en, this message translates to:
  /// **'Use default'**
  String get backupDestinationClear;

  /// No description provided for @backupEncryptionLabel.
  ///
  /// In en, this message translates to:
  /// **'Encrypt scheduled backups'**
  String get backupEncryptionLabel;

  /// No description provided for @backupEncryptionHelp.
  ///
  /// In en, this message translates to:
  /// **'Backups are sealed with AES-GCM using a passphrase stored on this device.'**
  String get backupEncryptionHelp;

  /// No description provided for @backupPassphraseSet.
  ///
  /// In en, this message translates to:
  /// **'Set passphrase'**
  String get backupPassphraseSet;

  /// No description provided for @backupPassphraseChange.
  ///
  /// In en, this message translates to:
  /// **'Change passphrase'**
  String get backupPassphraseChange;

  /// No description provided for @backupPassphraseClear.
  ///
  /// In en, this message translates to:
  /// **'Clear passphrase'**
  String get backupPassphraseClear;

  /// No description provided for @backupPassphraseConfigured.
  ///
  /// In en, this message translates to:
  /// **'Passphrase configured on this device.'**
  String get backupPassphraseConfigured;

  /// No description provided for @backupPassphraseNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'No passphrase configured on this device.'**
  String get backupPassphraseNotConfigured;

  /// No description provided for @backupPassphraseDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Scheduled backup passphrase'**
  String get backupPassphraseDialogTitle;

  /// No description provided for @backupPassphraseField.
  ///
  /// In en, this message translates to:
  /// **'Passphrase'**
  String get backupPassphraseField;

  /// No description provided for @backupPassphraseConfirmField.
  ///
  /// In en, this message translates to:
  /// **'Confirm passphrase'**
  String get backupPassphraseConfirmField;

  /// No description provided for @backupPassphraseTooShort.
  ///
  /// In en, this message translates to:
  /// **'Use at least 8 characters.'**
  String get backupPassphraseTooShort;

  /// No description provided for @backupPassphraseMismatch.
  ///
  /// In en, this message translates to:
  /// **'The passphrases do not match.'**
  String get backupPassphraseMismatch;

  /// No description provided for @backupPassphraseSaved.
  ///
  /// In en, this message translates to:
  /// **'Backup passphrase saved on this device.'**
  String get backupPassphraseSaved;

  /// No description provided for @backupPassphraseCleared.
  ///
  /// In en, this message translates to:
  /// **'Backup passphrase cleared.'**
  String get backupPassphraseCleared;

  /// No description provided for @backupPassphraseClearConfirm.
  ///
  /// In en, this message translates to:
  /// **'Clear the stored backup passphrase? Future encrypted automatic backups will fail until a passphrase is set again.'**
  String get backupPassphraseClearConfirm;

  /// No description provided for @manualBackupPassphraseTitle.
  ///
  /// In en, this message translates to:
  /// **'Optional passphrase'**
  String get manualBackupPassphraseTitle;

  /// No description provided for @manualBackupPassphraseHelp.
  ///
  /// In en, this message translates to:
  /// **'Enter a passphrase to seal this backup (.zmxenc). Leave empty for a plain SQLite file.'**
  String get manualBackupPassphraseHelp;

  /// No description provided for @backupSealedBadge.
  ///
  /// In en, this message translates to:
  /// **'SEALED'**
  String get backupSealedBadge;

  /// No description provided for @backupKindDatabase.
  ///
  /// In en, this message translates to:
  /// **'DB'**
  String get backupKindDatabase;

  /// No description provided for @backupKindJson.
  ///
  /// In en, this message translates to:
  /// **'JSON'**
  String get backupKindJson;

  /// No description provided for @backupSourceManual.
  ///
  /// In en, this message translates to:
  /// **'MANUAL'**
  String get backupSourceManual;

  /// No description provided for @backupSourceAutomatic.
  ///
  /// In en, this message translates to:
  /// **'AUTO'**
  String get backupSourceAutomatic;

  /// No description provided for @backupBrowserTitle.
  ///
  /// In en, this message translates to:
  /// **'Backup browser'**
  String get backupBrowserTitle;

  /// No description provided for @backupBrowserEmpty.
  ///
  /// In en, this message translates to:
  /// **'No backups found in the destination folder.'**
  String get backupBrowserEmpty;

  /// No description provided for @backupBrowserRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get backupBrowserRefresh;

  /// No description provided for @backupBrowserDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get backupBrowserDelete;

  /// No description provided for @backupBrowserDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete backup?'**
  String get backupBrowserDeleteTitle;

  /// No description provided for @backupBrowserDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete {name}? This cannot be undone.'**
  String backupBrowserDeleteConfirm(Object name);

  /// No description provided for @backupBrowserDeleted.
  ///
  /// In en, this message translates to:
  /// **'Backup deleted.'**
  String get backupBrowserDeleted;

  /// No description provided for @backupBrowserRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get backupBrowserRestore;

  /// No description provided for @backupSizeBytes.
  ///
  /// In en, this message translates to:
  /// **'{size} bytes'**
  String backupSizeBytes(Object size);

  /// No description provided for @restorePassphraseTitle.
  ///
  /// In en, this message translates to:
  /// **'Sealed backup'**
  String get restorePassphraseTitle;

  /// No description provided for @restorePassphrasePrompt.
  ///
  /// In en, this message translates to:
  /// **'This backup is sealed. Enter its passphrase.'**
  String get restorePassphrasePrompt;

  /// No description provided for @restoreWrongPassphrase.
  ///
  /// In en, this message translates to:
  /// **'That passphrase is incorrect or the backup is damaged.'**
  String get restoreWrongPassphrase;

  /// No description provided for @backupSqliteFileType.
  ///
  /// In en, this message translates to:
  /// **'ZayMax database backup'**
  String get backupSqliteFileType;

  /// No description provided for @backupJsonFileType.
  ///
  /// In en, this message translates to:
  /// **'ZayMax JSON backup'**
  String get backupJsonFileType;

  /// No description provided for @jsonExportTitle.
  ///
  /// In en, this message translates to:
  /// **'JSON export and import'**
  String get jsonExportTitle;

  /// No description provided for @jsonExportDescription.
  ///
  /// In en, this message translates to:
  /// **'Export all business data as a readable JSON file, or import a previous export. Local secrets and device settings are never exported.'**
  String get jsonExportDescription;

  /// No description provided for @jsonExportAction.
  ///
  /// In en, this message translates to:
  /// **'Export all (JSON)'**
  String get jsonExportAction;

  /// No description provided for @jsonImportAction.
  ///
  /// In en, this message translates to:
  /// **'Import JSON'**
  String get jsonImportAction;

  /// No description provided for @jsonExportDone.
  ///
  /// In en, this message translates to:
  /// **'Exported {rows} rows to {path}.'**
  String jsonExportDone(Object rows, Object path);

  /// No description provided for @jsonExportError.
  ///
  /// In en, this message translates to:
  /// **'Could not export data: {error}'**
  String jsonExportError(Object error);

  /// No description provided for @jsonImportPreviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Import preview'**
  String get jsonImportPreviewTitle;

  /// No description provided for @jsonImportExportedAt.
  ///
  /// In en, this message translates to:
  /// **'Exported at: {date}'**
  String jsonImportExportedAt(Object date);

  /// No description provided for @jsonImportOrganization.
  ///
  /// In en, this message translates to:
  /// **'Business id: {id}'**
  String jsonImportOrganization(Object id);

  /// No description provided for @jsonImportDifferentBusiness.
  ///
  /// In en, this message translates to:
  /// **'This export belongs to another business. Check \"This is the same business\" to import it anyway.'**
  String get jsonImportDifferentBusiness;

  /// No description provided for @jsonImportSameBusiness.
  ///
  /// In en, this message translates to:
  /// **'This is the same business'**
  String get jsonImportSameBusiness;

  /// No description provided for @jsonImportTotalRows.
  ///
  /// In en, this message translates to:
  /// **'{count} rows'**
  String jsonImportTotalRows(Object count);

  /// No description provided for @jsonImportModeMerge.
  ///
  /// In en, this message translates to:
  /// **'Merge (safe)'**
  String get jsonImportModeMerge;

  /// No description provided for @jsonImportModeReplace.
  ///
  /// In en, this message translates to:
  /// **'Replace everything'**
  String get jsonImportModeReplace;

  /// No description provided for @jsonImportMergeHelp.
  ///
  /// In en, this message translates to:
  /// **'Adds missing rows and keeps the newer version on conflicts. Importing the same file twice changes nothing.'**
  String get jsonImportMergeHelp;

  /// No description provided for @jsonImportReplaceHelp.
  ///
  /// In en, this message translates to:
  /// **'Deletes this business\'s data, then imports the file. A safety database backup is created first.'**
  String get jsonImportReplaceHelp;

  /// No description provided for @jsonImportReplaceType.
  ///
  /// In en, this message translates to:
  /// **'Type REPLACE to continue'**
  String get jsonImportReplaceType;

  /// No description provided for @jsonImportReplaceCheckbox.
  ///
  /// In en, this message translates to:
  /// **'I understand this is irreversible'**
  String get jsonImportReplaceCheckbox;

  /// No description provided for @jsonImportConfirm.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get jsonImportConfirm;

  /// No description provided for @jsonImportDone.
  ///
  /// In en, this message translates to:
  /// **'Import finished ({mode}): {applied} applied, {skipped} skipped.'**
  String jsonImportDone(Object mode, Object applied, Object skipped);

  /// No description provided for @jsonImportAppliedDetails.
  ///
  /// In en, this message translates to:
  /// **'Applied: {details}'**
  String jsonImportAppliedDetails(Object details);

  /// No description provided for @jsonImportFailed.
  ///
  /// In en, this message translates to:
  /// **'Import failed: {error}'**
  String jsonImportFailed(Object error);

  /// No description provided for @jsonImportInvalid.
  ///
  /// In en, this message translates to:
  /// **'This file is not a valid ZayMax JSON backup: {error}'**
  String jsonImportInvalid(Object error);

  /// No description provided for @manageSettingsRequired.
  ///
  /// In en, this message translates to:
  /// **'You need the manage settings permission for this action.'**
  String get manageSettingsRequired;

  /// No description provided for @continueAction.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueAction;

  /// No description provided for @undo.
  ///
  /// In en, this message translates to:
  /// **'UNDO'**
  String get undo;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @deletedItem.
  ///
  /// In en, this message translates to:
  /// **'Deleted {name}'**
  String deletedItem(Object name);

  /// No description provided for @attachment.
  ///
  /// In en, this message translates to:
  /// **'Attachment'**
  String get attachment;

  /// No description provided for @viewAttachment.
  ///
  /// In en, this message translates to:
  /// **'View attachment'**
  String get viewAttachment;

  /// No description provided for @attachmentMissing.
  ///
  /// In en, this message translates to:
  /// **'Attachment file is missing.'**
  String get attachmentMissing;

  /// No description provided for @attachmentOpenError.
  ///
  /// In en, this message translates to:
  /// **'Could not open attachment.'**
  String get attachmentOpenError;

  /// No description provided for @openAttachment.
  ///
  /// In en, this message translates to:
  /// **'Open externally'**
  String get openAttachment;

  /// No description provided for @attachmentRemoved.
  ///
  /// In en, this message translates to:
  /// **'Attachment removed.'**
  String get attachmentRemoved;

  /// No description provided for @removeAttachment.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get removeAttachment;

  /// No description provided for @noAttachmentSelected.
  ///
  /// In en, this message translates to:
  /// **'No receipt attached'**
  String get noAttachmentSelected;

  /// No description provided for @attachmentPickFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not pick attachment.'**
  String get attachmentPickFailed;

  /// No description provided for @attachReceipt.
  ///
  /// In en, this message translates to:
  /// **'Attach receipt'**
  String get attachReceipt;

  /// No description provided for @changeAttachment.
  ///
  /// In en, this message translates to:
  /// **'Change receipt'**
  String get changeAttachment;

  /// No description provided for @posShortcutsTitle.
  ///
  /// In en, this message translates to:
  /// **'Keyboard shortcuts'**
  String get posShortcutsTitle;

  /// No description provided for @posShortcutF2.
  ///
  /// In en, this message translates to:
  /// **'F2'**
  String get posShortcutF2;

  /// No description provided for @posShortcutF2Desc.
  ///
  /// In en, this message translates to:
  /// **'Focus search'**
  String get posShortcutF2Desc;

  /// No description provided for @posShortcutF4.
  ///
  /// In en, this message translates to:
  /// **'F4'**
  String get posShortcutF4;

  /// No description provided for @posShortcutF4Desc.
  ///
  /// In en, this message translates to:
  /// **'Hold current cart'**
  String get posShortcutF4Desc;

  /// No description provided for @posShortcutF9.
  ///
  /// In en, this message translates to:
  /// **'F9'**
  String get posShortcutF9;

  /// No description provided for @posShortcutF9Desc.
  ///
  /// In en, this message translates to:
  /// **'Checkout'**
  String get posShortcutF9Desc;

  /// No description provided for @posShortcutEsc.
  ///
  /// In en, this message translates to:
  /// **'Esc'**
  String get posShortcutEsc;

  /// No description provided for @posShortcutEscDesc.
  ///
  /// In en, this message translates to:
  /// **'Clear search / close dialog'**
  String get posShortcutEscDesc;

  /// No description provided for @posShortcutQuestion.
  ///
  /// In en, this message translates to:
  /// **'?'**
  String get posShortcutQuestion;

  /// No description provided for @posShortcutQuestionDesc.
  ///
  /// In en, this message translates to:
  /// **'Show this help'**
  String get posShortcutQuestionDesc;

  /// No description provided for @posShortcutEnter.
  ///
  /// In en, this message translates to:
  /// **'Enter'**
  String get posShortcutEnter;

  /// No description provided for @posShortcutEnterDesc.
  ///
  /// In en, this message translates to:
  /// **'Add product by barcode/SKU'**
  String get posShortcutEnterDesc;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'my'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'my':
      return AppLocalizationsMy();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
