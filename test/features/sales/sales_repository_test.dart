@Tags(['database'])
library;

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zaymax/core/database/app_database.dart';
import 'package:zaymax/core/errors/app_failure.dart';
import 'package:zaymax/core/utils/result.dart';
import 'package:zaymax/features/inventory/data/inventory_repository_impl.dart';
import 'package:zaymax/features/inventory/domain/entities/inventory_entities.dart';
import 'package:zaymax/features/customers/data/customer_repository_impl.dart';
import 'package:zaymax/features/customers/domain/entities/customer_entities.dart';
import 'package:zaymax/features/sales/data/sales_repository_impl.dart';
import 'package:zaymax/features/sales/domain/entities/sales_entities.dart';

/// Requires a native sqlite3 library. Run with `flutter test --tags database`.
void main() {
  late AppDatabase database;
  late SalesRepositoryImpl sales;
  late InventoryRepositoryImpl inventory;

  const org = 'org-1';
  const otherOrg = 'org-2';
  const user = 'user-1';
  const branch = 'branch-main';
  const secondBranch = 'branch-second';
  const variantA = 'variant-a';
  const variantB = 'variant-b';

  Future<void> stock(String variantId, int quantity) async {
    await inventory.applyAdjustment(
      organizationId: org,
      userId: user,
      deviceId: 'device-1',
      draft: StockAdjustmentDraft(
        branchId: branch,
        variantId: variantId,
        countedQuantity: quantity,
        reason: 'Opening',
      ),
    );
  }

  Future<int> onHand(String variantId) async {
    final row = await (database.select(database.inventoryLevels)
          ..where(
            (t) =>
                t.branchId.equals(branch) &
                t.productVariantId.equals(variantId),
          ))
        .getSingleOrNull();
    return row?.quantityOnHand ?? 0;
  }

  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    sales = SalesRepositoryImpl(database);
    inventory = InventoryRepositoryImpl(database);

    await database.into(database.users).insert(
          UsersCompanion.insert(
            id: user,
            username: 'owner',
            displayName: 'Owner',
            passwordHash: 'x',
          ),
        );
    for (final organizationId in [org, otherOrg]) {
      await database.into(database.organizations).insert(
            OrganizationsCompanion.insert(
              id: organizationId,
              name: organizationId,
              ownerUserId: user,
            ),
          );
    }
    await database.into(database.memberships).insert(
          MembershipsCompanion.insert(
            id: 'membership-owner',
            userId: user,
            organizationId: org,
            isOwner: const Value(true),
          ),
        );
    await database.into(database.branches).insert(
          BranchesCompanion.insert(
            id: branch,
            organizationId: org,
            name: 'Main',
            isMain: const Value(true),
          ),
        );
    await database.into(database.branches).insert(
          BranchesCompanion.insert(
            id: secondBranch,
            organizationId: org,
            name: 'Second',
          ),
        );
    await database.into(database.units).insert(
          UnitsCompanion.insert(
            id: 'unit-1',
            organizationId: org,
            name: 'Piece',
            symbol: 'pcs',
          ),
        );
    await database.into(database.products).insert(
          ProductsCompanion.insert(
            id: 'product-1',
            organizationId: org,
            name: 'Basic T-Shirt',
            unitId: 'unit-1',
          ),
        );
    await database.into(database.productVariants).insert(
          ProductVariantsCompanion.insert(
            id: variantA,
            organizationId: org,
            productId: 'product-1',
            sku: 'BAS-0001',
            costPriceMinor: 3000,
            sellingPriceMinor: 5000,
          ),
        );
    await database.into(database.productVariants).insert(
          ProductVariantsCompanion.insert(
            id: variantB,
            organizationId: org,
            productId: 'product-1',
            sku: 'BAS-0002',
            costPriceMinor: 2000,
            sellingPriceMinor: 3500,
          ),
        );
    await database.into(database.organizationSettings).insert(
          OrganizationSettingsCompanion.insert(
            organizationId: org,
            key: 'require_open_shift_for_cash',
            value: 'false',
          ),
        );
  });

  tearDown(() => database.close());

  test('POS search filters products by SKU in SQLite', () async {
    final matches = await sales
        .watchPosProducts(
          organizationId: org,
          branchId: branch,
          query: 'BAS-0001',
        )
        .first;
    final missing = await sales
        .watchPosProducts(
          organizationId: org,
          branchId: branch,
          query: 'missing',
        )
        .first;
    expect(matches.map((product) => product.variantId), [variantA]);
    expect(missing, isEmpty);
  });

  test('a cash sale writes sale, items, payment and stock movement atomically',
      () async {
    await stock(variantA, 10);

    final result = await sales.completeCashSale(
      organizationId: org,
      userId: user,
      deviceId: 'device-1',
      draft: const SaleDraft(
        branchId: branch,
        lines: [
          SaleLineDraft(
            variantId: variantA,
            quantity: 2,
            unitPriceMinor: 5000,
          ),
        ],
        tenderedMinor: 10000,
        idempotencyKey: 'checkout-1',
      ),
    );

    expect(result, isA<Success<CompletedSale>>());
    final sale = (result as Success<CompletedSale>).value;
    expect(sale.subtotalMinor, 10000);
    expect(sale.totalMinor, 10000);
    expect(sale.changeMinor, 0);
    expect(sale.receiptNumber, startsWith('ZM-'));

    expect(await onHand(variantA), 8);
    final items = await database.select(database.saleItems).get();
    expect(items, hasLength(1));
    expect(items.single.unitCostMinor, 3000);
    expect(items.single.lineTotalMinor, 10000);

    final payments = await database.select(database.salePayments).get();
    expect(payments.single.amountMinor, 10000);
    expect(payments.single.paymentMethod, 'cash');

    final movements = await database.select(database.stockMovements).get();
    final saleMovements = movements
        .where((m) => m.movementType == StockMovementType.saleIssued.code)
        .toList();
    expect(saleMovements, hasLength(1));
    expect(saleMovements.single.quantityDelta, -2);
    expect(saleMovements.single.quantityAfter, 8);
    expect(saleMovements.single.referenceId, sale.id);
  });

  test('split payments allocate amounts and change by payment method',
      () async {
    await stock(variantA, 5);

    final result = await sales.completeCashSale(
      organizationId: org,
      userId: user,
      deviceId: 'device-1',
      draft: const SaleDraft(
        branchId: branch,
        lines: [
          SaleLineDraft(variantId: variantA, quantity: 2, unitPriceMinor: 5000),
        ],
        tenderedMinor: 0,
        idempotencyKey: 'checkout-split-tender',
        payments: [
          SalePaymentDraft(
            paymentMethod: SalePaymentMethod.cash,
            amountMinor: 5000,
          ),
          SalePaymentDraft(
            paymentMethod: SalePaymentMethod.card,
            amountMinor: 6000,
          ),
        ],
      ),
    );

    final sale = (result as Success<CompletedSale>).value;
    expect(sale.amountPaidMinor, 10000);
    expect(sale.changeMinor, 1000);
    final payments = await database.select(database.salePayments).get();
    expect(payments.map((payment) => payment.paymentMethod), ['cash', 'card']);
    expect(payments.map((payment) => payment.amountMinor), [4000, 6000]);
    expect(payments.map((payment) => payment.changeMinor), [1000, 0]);
    final transactions = await (database.select(database.financialTransactions)
          ..where((row) => row.transactionType.equals('sale_payment')))
        .get();
    expect(transactions.map((row) => row.paymentMethod), ['cash', 'card']);
    expect(transactions.map((row) => row.amountMinor), [4000, 6000]);
  });

  test('a percentage discount is recorded and reduces the total', () async {
    await stock(variantA, 5);

    final result = await sales.completeCashSale(
      organizationId: org,
      userId: user,
      deviceId: 'device-1',
      draft: const SaleDraft(
        branchId: branch,
        lines: [
          SaleLineDraft(
            variantId: variantA,
            quantity: 2,
            unitPriceMinor: 5000,
          ),
        ],
        tenderedMinor: 10000,
        idempotencyKey: 'checkout-discount',
        discount: SaleDiscountDraft(
          type: SaleDiscountType.percentage,
          value: 1000,
          reason: 'Loyal customer',
        ),
      ),
    );

    final sale = (result as Success<CompletedSale>).value;
    expect(sale.discountMinor, 1000);
    expect(sale.totalMinor, 9000);
    expect(sale.changeMinor, 1000);

    final discounts = await database.select(database.saleDiscounts).get();
    expect(discounts.single.amountMinor, 1000);
    expect(discounts.single.authorizedBy, user);
  });

  test('shop discount and tax settings determine the charged total', () async {
    await stock(variantA, 5);
    await (database.update(database.organizations)
          ..where((row) => row.id.equals(org)))
        .write(
      const OrganizationsCompanion(
        discountEnabled: Value(true),
        discountType: Value('PERCENTAGE'),
        discountValue: Value(1000),
        taxPercentageBasisPoints: Value(1000),
      ),
    );

    final result = await sales.completeCashSale(
      organizationId: org,
      userId: user,
      deviceId: 'device-1',
      draft: const SaleDraft(
        branchId: branch,
        lines: [
          SaleLineDraft(variantId: variantA, quantity: 2, unitPriceMinor: 5000),
        ],
        tenderedMinor: 10000,
        idempotencyKey: 'checkout-shop-pricing',
      ),
    );

    final completed = (result as Success<CompletedSale>).value;
    expect(completed.subtotalMinor, 10000);
    expect(completed.discountMinor, 1000);
    expect(completed.taxMinor, 900);
    expect(completed.totalMinor, 9900);
    expect(completed.changeMinor, 100);
    final stored = (await database.select(database.sales).getSingle());
    expect(stored.taxMinor, 900);
    final discounts = await database.select(database.saleDiscounts).get();
    expect(discounts.single.reason, 'Default shop discount');
  });

  test('insufficient stock rolls the whole sale back', () async {
    await stock(variantA, 5);
    await stock(variantB, 1);

    final result = await sales.completeCashSale(
      organizationId: org,
      userId: user,
      deviceId: 'device-1',
      draft: const SaleDraft(
        branchId: branch,
        lines: [
          SaleLineDraft(
            variantId: variantA,
            quantity: 1,
            unitPriceMinor: 5000,
          ),
          SaleLineDraft(
            variantId: variantB,
            quantity: 4,
            unitPriceMinor: 3500,
          ),
        ],
        tenderedMinor: 50000,
        idempotencyKey: 'checkout-oversell',
      ),
    );

    expect(result, isA<FailureResult<CompletedSale>>());
    expect(await onHand(variantA), 5);
    expect(await onHand(variantB), 1);
    expect(await database.select(database.sales).get(), isEmpty);
    expect(await database.select(database.saleItems).get(), isEmpty);
    expect(await database.select(database.salePayments).get(), isEmpty);
  });

  test('a repeated checkout key returns the original sale once', () async {
    await stock(variantA, 10);
    const draft = SaleDraft(
      branchId: branch,
      lines: [
        SaleLineDraft(variantId: variantA, quantity: 3, unitPriceMinor: 5000),
      ],
      tenderedMinor: 15000,
      idempotencyKey: 'checkout-retry',
    );

    final first = await sales.completeCashSale(
      organizationId: org,
      userId: user,
      deviceId: 'device-1',
      draft: draft,
    );
    final second = await sales.completeCashSale(
      organizationId: org,
      userId: user,
      deviceId: 'device-1',
      draft: draft,
    );

    final firstSale = (first as Success<CompletedSale>).value;
    final secondSale = (second as Success<CompletedSale>).value;
    expect(secondSale.id, firstSale.id);
    expect(await onHand(variantA), 7);
    expect(await database.select(database.sales).get(), hasLength(1));
  });

  test(
      'customer credit posts only paid tenders to cash and the rest to account',
      () async {
    await stock(variantA, 5);
    await database.into(database.customers).insert(
          CustomersCompanion.insert(
            id: 'credit-customer',
            organizationId: org,
            name: 'Credit customer',
            creditLimitMinor: const Value(16000),
          ),
        );

    final partial = await sales.completeCashSale(
      organizationId: org,
      userId: user,
      deviceId: 'device-1',
      draft: const SaleDraft(
        branchId: branch,
        customerId: 'credit-customer',
        lines: [
          SaleLineDraft(variantId: variantA, quantity: 2, unitPriceMinor: 5000),
        ],
        tenderedMinor: 4000,
        idempotencyKey: 'checkout-credit-partial',
      ),
    );
    final partialSale = (partial as Success<CompletedSale>).value;
    expect(partialSale.amountPaidMinor, 4000);
    expect(partialSale.totalMinor, 10000);
    expect(
      (await database.select(database.financialTransactions).get())
          .map((row) => row.amountMinor),
      [4000],
    );
    final firstAccountEntry =
        await (database.select(database.customerTransactions)
              ..where((row) => row.referenceId.equals(partialSale.id)))
            .getSingle();
    expect(firstAccountEntry.amountMinor, 6000);
    expect(firstAccountEntry.balanceAfterMinor, 6000);
    final customerSummary =
        await sales.watchCustomers(organizationId: org).first;
    expect(customerSummary.single.balanceMinor, 6000);
    expect(customerSummary.single.creditLimitMinor, 16000);

    final onAccount = await sales.completeCashSale(
      organizationId: org,
      userId: user,
      deviceId: 'device-1',
      draft: const SaleDraft(
        branchId: branch,
        customerId: 'credit-customer',
        lines: [
          SaleLineDraft(variantId: variantA, quantity: 1, unitPriceMinor: 5000),
        ],
        tenderedMinor: 0,
        idempotencyKey: 'checkout-credit-full',
      ),
    );
    expect(onAccount, isA<Success<CompletedSale>>());
    expect(await database.select(database.salePayments).get(), hasLength(1));
    expect(
      await database.select(database.financialTransactions).get(),
      hasLength(1),
    );
    final accountEntries =
        await database.select(database.customerTransactions).get();
    expect(accountEntries.map((row) => row.amountMinor), [6000, 5000]);
    expect(accountEntries.last.balanceAfterMinor, 11000);
    final creditAuditEvents = await (database.select(database.auditEvents)
          ..where((row) => row.action.equals('sale.credit_charged')))
        .get();
    expect(creditAuditEvents, hasLength(2));
    expect(
      creditAuditEvents.map((row) => row.entityId).toSet(),
      {partialSale.id, (onAccount as Success<CompletedSale>).value.id},
    );
  });

  test('credit sale exceeding the configured limit is rejected atomically',
      () async {
    await stock(variantA, 4);
    await database.into(database.customers).insert(
          CustomersCompanion.insert(
            id: 'limited-customer',
            organizationId: org,
            name: 'Limited customer',
            creditLimitMinor: const Value(5999),
          ),
        );

    final result = await sales.completeCashSale(
      organizationId: org,
      userId: user,
      deviceId: 'device-1',
      draft: const SaleDraft(
        branchId: branch,
        customerId: 'limited-customer',
        lines: [
          SaleLineDraft(variantId: variantA, quantity: 2, unitPriceMinor: 5000),
        ],
        tenderedMinor: 4000,
        idempotencyKey: 'checkout-credit-over-limit',
      ),
    );

    expect(result, isA<FailureResult<CompletedSale>>());
    expect(await onHand(variantA), 4);
    expect(await database.select(database.sales).get(), isEmpty);
    expect(await database.select(database.customerTransactions).get(), isEmpty);
    expect(
      await database.select(database.financialTransactions).get(),
      isEmpty,
    );
  });

  test('customer settlement reduces debt and records one cash inflow',
      () async {
    final customerRepository = CustomerRepositoryImpl(database);
    await database.into(database.customers).insert(
          CustomersCompanion.insert(
            id: 'settlement-customer',
            organizationId: org,
            name: 'Settlement customer',
          ),
        );
    await database.into(database.customerTransactions).insert(
          CustomerTransactionsCompanion.insert(
            id: 'opening-debt',
            organizationId: org,
            customerId: 'settlement-customer',
            transactionType: 'opening_balance',
            amountMinor: 7000,
            balanceAfterMinor: 7000,
          ),
        );
    const payment = CustomerPaymentDraft(
      branchId: branch,
      amountMinor: 2500,
      paymentMethod: 'wavepay',
      idempotencyKey: 'settlement-once',
      reference: 'wave receipt 42',
    );

    final first = await customerRepository.recordPayment(
      organizationId: org,
      userId: user,
      customerId: 'settlement-customer',
      payment: payment,
    );
    final retry = await customerRepository.recordPayment(
      organizationId: org,
      userId: user,
      customerId: 'settlement-customer',
      payment: payment,
    );

    expect(first, isA<Success<void>>());
    expect(retry, isA<Success<void>>());
    final entries = await database.select(database.customerTransactions).get();
    expect(entries, hasLength(2));
    expect(entries.last.amountMinor, -2500);
    expect(entries.last.balanceAfterMinor, 4500);
    final detail = await customerRepository.customerDetail(
      organizationId: org,
      customerId: 'settlement-customer',
    );
    expect(detail?.balanceMinor, 4500);
    final financial =
        await database.select(database.financialTransactions).get();
    expect(financial, hasLength(1));
    expect(financial.single.amountMinor, 2500);
    expect(financial.single.paymentMethod, 'wavepay');

    final overpayment = await customerRepository.recordPayment(
      organizationId: org,
      userId: user,
      customerId: 'settlement-customer',
      payment: const CustomerPaymentDraft(
        branchId: branch,
        amountMinor: 5000,
        paymentMethod: 'cash',
        idempotencyKey: 'settlement-overpay',
      ),
    );
    expect(overpayment, isA<FailureResult<void>>());
    expect(
      await database.select(database.customerTransactions).get(),
      hasLength(2),
    );
  });

  test('tendered cash below the total is rejected', () async {
    await stock(variantA, 4);

    final result = await sales.completeCashSale(
      organizationId: org,
      userId: user,
      deviceId: 'device-1',
      draft: const SaleDraft(
        branchId: branch,
        lines: [
          SaleLineDraft(variantId: variantA, quantity: 2, unitPriceMinor: 5000),
        ],
        tenderedMinor: 9000,
        idempotencyKey: 'checkout-underpaid',
      ),
    );

    expect(result, isA<FailureResult<CompletedSale>>());
    expect(await onHand(variantA), 4);
    expect(await database.select(database.sales).get(), isEmpty);
  });

  test('a stale cart price is rejected instead of charged', () async {
    await stock(variantA, 4);

    final result = await sales.completeCashSale(
      organizationId: org,
      userId: user,
      deviceId: 'device-1',
      draft: const SaleDraft(
        branchId: branch,
        lines: [
          SaleLineDraft(variantId: variantA, quantity: 1, unitPriceMinor: 1),
        ],
        tenderedMinor: 1,
        idempotencyKey: 'checkout-stale-price',
      ),
    );

    expect(result, isA<FailureResult<CompletedSale>>());
    expect(await database.select(database.sales).get(), isEmpty);
  });

  test('an empty cart is rejected', () async {
    final result = await sales.completeCashSale(
      organizationId: org,
      userId: user,
      deviceId: 'device-1',
      draft: const SaleDraft(
        branchId: branch,
        lines: [],
        tenderedMinor: 0,
        idempotencyKey: 'checkout-empty',
      ),
    );

    expect(result, isA<FailureResult<CompletedSale>>());
  });

  test('another organization cannot sell this branch stock', () async {
    await stock(variantA, 5);

    final result = await sales.completeCashSale(
      organizationId: otherOrg,
      userId: user,
      deviceId: 'device-1',
      draft: const SaleDraft(
        branchId: branch,
        lines: [
          SaleLineDraft(variantId: variantA, quantity: 1, unitPriceMinor: 5000),
        ],
        tenderedMinor: 5000,
        idempotencyKey: 'checkout-cross-tenant',
      ),
    );

    expect(result, isA<FailureResult<CompletedSale>>());
    expect(await onHand(variantA), 5);
    expect(await database.select(database.sales).get(), isEmpty);
  });

  test('employee cannot sell stock in an unassigned branch', () async {
    await stock(variantA, 5);
    const employee = 'employee-1';
    await database.into(database.users).insert(
          UsersCompanion.insert(
            id: employee,
            username: 'cashier',
            displayName: 'Cashier',
            passwordHash: 'x',
          ),
        );
    await database.into(database.memberships).insert(
          MembershipsCompanion.insert(
            id: 'membership-cashier',
            userId: employee,
            organizationId: org,
          ),
        );
    await database.into(database.memberBranches).insert(
          const MemberBranchRow(
            membershipId: 'membership-cashier',
            branchId: secondBranch,
          ),
        );

    final result = await sales.completeCashSale(
      organizationId: org,
      userId: employee,
      deviceId: 'device-1',
      draft: const SaleDraft(
        branchId: branch,
        lines: [
          SaleLineDraft(variantId: variantA, quantity: 1, unitPriceMinor: 5000),
        ],
        tenderedMinor: 5000,
        idempotencyKey: 'checkout-forbidden-branch',
      ),
    );

    expect(result, isA<FailureResult<CompletedSale>>());
    expect(
      (result as FailureResult<CompletedSale>).failure,
      isA<PermissionFailure>(),
    );
    expect(await onHand(variantA), 5);
    expect(await database.select(database.sales).get(), isEmpty);
  });

  test('daily summary and receipt read back real stored values', () async {
    await stock(variantA, 10);
    final sale = (await sales.completeCashSale(
      organizationId: org,
      userId: user,
      deviceId: 'device-1',
      draft: const SaleDraft(
        branchId: branch,
        lines: [
          SaleLineDraft(variantId: variantA, quantity: 2, unitPriceMinor: 5000),
        ],
        tenderedMinor: 20000,
        idempotencyKey: 'checkout-summary',
      ),
    ) as Success<CompletedSale>)
        .value;

    final summary = await sales
        .watchDailySummary(
          organizationId: org,
          branchId: branch,
          day: DateTime.now(),
        )
        .first;
    expect(summary.transactionCount, 1);
    expect(summary.revenueMinor, 10000);

    final history =
        await sales.watchSales(organizationId: org, branchId: branch).first;
    expect(history, hasLength(1));
    expect(history.single.itemQuantity, 2);
    expect(
      await sales
          .watchSales(
            organizationId: org,
            branchId: branch,
            query: history.single.receiptNumber,
          )
          .first,
      hasLength(1),
    );
    expect(
      await sales
          .watchSales(
            organizationId: org,
            branchId: branch,
            limit: 1,
            offset: 1,
          )
          .first,
      isEmpty,
    );

    final receipt =
        await sales.saleReceipt(organizationId: org, saleId: sale.id);
    expect(receipt, isNotNull);
    expect(receipt!.lines, hasLength(1));
    expect(receipt.lines.single.quantity, 2);
    expect(receipt.sale.changeMinor, 10000);

    final foreign =
        await sales.saleReceipt(organizationId: otherOrg, saleId: sale.id);
    expect(foreign, isNull);
  });

  test('cash checkout requires a shift but non-cash checkout remains available',
      () async {
    await database.into(database.organizationSettings).insertOnConflictUpdate(
          OrganizationSettingsCompanion.insert(
            organizationId: org,
            key: 'require_open_shift_for_cash',
            value: 'true',
          ),
        );
    await stock(variantA, 4);

    final cashResult = await sales.completeCashSale(
      organizationId: org,
      userId: user,
      deviceId: 'device-1',
      draft: const SaleDraft(
        branchId: branch,
        lines: [
          SaleLineDraft(variantId: variantA, quantity: 1, unitPriceMinor: 5000),
        ],
        tenderedMinor: 5000,
        idempotencyKey: 'cash-requires-shift',
      ),
    );
    expect(cashResult, isA<FailureResult<CompletedSale>>());

    final nonCashResult = await sales.completeCashSale(
      organizationId: org,
      userId: user,
      deviceId: 'device-1',
      draft: const SaleDraft(
        branchId: branch,
        lines: [
          SaleLineDraft(variantId: variantA, quantity: 1, unitPriceMinor: 5000),
        ],
        tenderedMinor: 0,
        idempotencyKey: 'noncash-no-shift',
        payments: [
          SalePaymentDraft(
            paymentMethod: SalePaymentMethod.card,
            amountMinor: 5000,
          ),
        ],
      ),
    );
    expect(nonCashResult, isA<Success<CompletedSale>>());
  });

  test('checkout enforces the manager discount cap in the repository',
      () async {
    await stock(variantA, 4);
    await (database.update(database.memberships)
          ..where((row) => row.userId.equals(user)))
        .write(const MembershipsCompanion(isOwner: Value(false)));

    final result = await sales.completeCashSale(
      organizationId: org,
      userId: user,
      deviceId: 'device-1',
      draft: const SaleDraft(
        branchId: branch,
        lines: [
          SaleLineDraft(variantId: variantA, quantity: 1, unitPriceMinor: 5000),
        ],
        tenderedMinor: 3000,
        idempotencyKey: 'discount-cap-rejected',
        discount: SaleDiscountDraft(
          type: SaleDiscountType.percentage,
          value: 4000,
          reason: 'Over manager cap',
        ),
      ),
    );

    expect(result, isA<FailureResult<CompletedSale>>());
    expect(await onHand(variantA), 4);
    expect(await database.select(database.sales).get(), isEmpty);
  });

  test('void reverses ledger and restores stock exactly once', () async {
    await stock(variantA, 4);
    final completed = (await sales.completeCashSale(
      organizationId: org,
      userId: user,
      deviceId: 'device-1',
      draft: const SaleDraft(
        branchId: branch,
        lines: [
          SaleLineDraft(variantId: variantA, quantity: 2, unitPriceMinor: 5000),
        ],
        tenderedMinor: 10000,
        idempotencyKey: 'void-regression',
      ),
    ) as Success<CompletedSale>)
        .value;
    expect(await onHand(variantA), 2);

    final voided = await sales.voidSale(
      organizationId: org,
      userId: user,
      deviceId: 'device-1',
      saleId: completed.id,
      reason: 'Duplicate checkout',
    );
    expect(voided, isA<Success<void>>());
    expect(await onHand(variantA), 4);

    final sum = database.financialTransactions.amountMinor.sum();
    final row = await (database.selectOnly(database.financialTransactions)
          ..addColumns([sum])
          ..where(
            database.financialTransactions.referenceType.equals('sale') &
                database.financialTransactions.referenceId.equals(completed.id),
          ))
        .getSingle();
    expect(row.read(sum), 0);

    final repeated = await sales.voidSale(
      organizationId: org,
      userId: user,
      deviceId: 'device-1',
      saleId: completed.id,
      reason: 'Duplicate checkout',
    );
    expect(repeated, isA<Success<void>>());
    expect(await onHand(variantA), 4);
  });
}
