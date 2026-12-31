@Tags(['database'])
library;

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zaymax/core/database/app_database.dart';
import 'package:zaymax/core/errors/app_failure.dart';
import 'package:zaymax/core/utils/result.dart';
import 'package:zaymax/features/inventory/data/inventory_repository_impl.dart';
import 'package:zaymax/features/inventory/domain/entities/inventory_entities.dart';
import 'package:zaymax/features/orders/data/order_repository_impl.dart';
import 'package:zaymax/features/orders/domain/entities/order_entities.dart';

/// Requires a native sqlite3 library. Run with `flutter test --tags database`.
void main() {
  late AppDatabase database;
  late OrderRepositoryImpl orders;
  late InventoryRepositoryImpl inventory;

  const org = 'org-1';
  const owner = 'user-owner';
  const employee = 'user-employee';
  const branch = 'branch-main';
  const secondBranch = 'branch-second';
  const variantA = 'variant-a';
  const customer = 'customer-1';

  Future<void> stock(String variantId, int quantity) async {
    await inventory.applyAdjustment(
      organizationId: org,
      userId: owner,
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

  Future<int> customerBalance() async {
    final rows = await database.select(database.customerTransactions).get();
    return rows.fold<int>(0, (sum, row) => sum + row.amountMinor);
  }

  Future<OrderRow> orderRow(String id) =>
      (database.select(database.orders)..where((t) => t.id.equals(id)))
          .getSingle();

  OrderDraft draft({
    String key = 'order-1',
    int quantity = 2,
    int price = 5000,
    int discount = 0,
    int fee = 2000,
    String branchId = branch,
  }) =>
      OrderDraft(
        branchId: branchId,
        source: OrderSource.facebook,
        customerId: customer,
        lines: [
          OrderLineDraft(
            variantId: variantA,
            quantity: quantity,
            unitPriceMinor: price,
          ),
        ],
        discountMinor: discount,
        deliveryFeeMinor: fee,
        idempotencyKey: key,
      );

  Future<String> create({String user = owner, OrderDraft? input}) async {
    final result = await orders.createOrder(
      organizationId: org,
      userId: user,
      draft: input ?? draft(),
    );
    return (result as Success<String>).value;
  }

  Future<Result<void>> move(String orderId, OrderStatus status) =>
      orders.transition(
        organizationId: org,
        userId: owner,
        deviceId: 'device-1',
        orderId: orderId,
        status: status,
      );

  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    orders = OrderRepositoryImpl(database);
    inventory = InventoryRepositoryImpl(database);

    for (final (id, name) in [(owner, 'owner'), (employee, 'staff')]) {
      await database.into(database.users).insert(
            UsersCompanion.insert(
              id: id,
              username: name,
              displayName: name,
              passwordHash: 'x',
            ),
          );
    }
    await database.into(database.organizations).insert(
          OrganizationsCompanion.insert(
            id: org,
            name: 'Shop',
            ownerUserId: owner,
          ),
        );
    await database.into(database.memberships).insert(
          MembershipsCompanion.insert(
            id: 'membership-owner',
            userId: owner,
            organizationId: org,
            isOwner: const Value(true),
          ),
        );
    // Employee with branch access to the main branch but no roles, so no
    // apply_discounts permission.
    await database.into(database.memberships).insert(
          MembershipsCompanion.insert(
            id: 'membership-employee',
            userId: employee,
            organizationId: org,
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
    await database.into(database.memberBranches).insert(
          const MemberBranchRow(
            membershipId: 'membership-employee',
            branchId: branch,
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
    await database.into(database.customers).insert(
          CustomersCompanion.insert(
            id: customer,
            organizationId: org,
            name: 'Ko Aung',
          ),
        );
  });

  tearDown(() => database.close());

  test('creating an order is idempotent and does not touch stock', () async {
    await stock(variantA, 10);
    final first = await create();
    final second = await create();

    expect(second, first);
    expect(await database.select(database.orders).get(), hasLength(1));
    expect(await database.select(database.orderItems).get(), hasLength(1));
    expect(await onHand(variantA), 10);
    expect(await customerBalance(), 0);

    final order = await orderRow(first);
    expect(order.status, OrderStatus.draft.code);
    expect(order.subtotalMinor, 10000);
    expect(order.totalMinor, 12000);
  });

  test('confirming deducts stock and charges the customer', () async {
    await stock(variantA, 10);
    final id = await create();

    expect(await move(id, OrderStatus.confirmed), isA<Success<void>>());
    expect(await onHand(variantA), 8);

    final movements = (await database.select(database.stockMovements).get())
        .where((m) => m.movementType == StockMovementType.orderAllocated.code)
        .toList();
    expect(movements, hasLength(1));
    expect(movements.single.quantityDelta, -2);
    expect(movements.single.referenceId, id);

    expect(await customerBalance(), 12000);
    final charge =
        await database.select(database.customerTransactions).getSingle();
    expect(charge.transactionType, 'order_charge');
    expect(charge.balanceAfterMinor, 12000);
  });

  test('payments reduce the balance and update payment status', () async {
    await stock(variantA, 10);
    final id = await create();
    await move(id, OrderStatus.confirmed);

    final partial = await orders.recordPayment(
      organizationId: org,
      userId: owner,
      orderId: id,
      amountMinor: 5000,
      idempotencyKey: 'order-payment-1',
    );
    expect(partial, isA<Success<void>>());
    expect((await orderRow(id)).paymentStatus, 'partial');
    expect(await customerBalance(), 7000);

    await orders.recordPayment(
      organizationId: org,
      userId: owner,
      orderId: id,
      amountMinor: 7000,
      idempotencyKey: 'order-payment-2',
    );
    expect((await orderRow(id)).paymentStatus, 'paid');
    expect(await customerBalance(), 0);

    final over = await orders.recordPayment(
      organizationId: org,
      userId: owner,
      orderId: id,
      amountMinor: 1,
      idempotencyKey: 'order-payment-over',
    );
    expect(over, isA<FailureResult<void>>());
    expect(await customerBalance(), 0);
  });

  test('cancelling a confirmed order releases stock and reverses the charge',
      () async {
    await stock(variantA, 10);
    final id = await create();
    await move(id, OrderStatus.confirmed);
    await orders.recordPayment(
      organizationId: org,
      userId: owner,
      orderId: id,
      amountMinor: 3000,
      idempotencyKey: 'order-payment-cancel',
    );

    expect(await move(id, OrderStatus.cancelled), isA<Success<void>>());
    expect(await onHand(variantA), 10);

    final released = (await database.select(database.stockMovements).get())
        .where((m) => m.movementType == StockMovementType.orderReleased.code);
    expect(released, hasLength(1));

    // The charge, payment, cancellation, and cash-refund entries net to zero.
    expect(await customerBalance(), 0);
    final ledgerRefund = await (database.select(database.customerTransactions)
          ..where(
            (row) => row.transactionType.equals('order_cancelled_refund'),
          ))
        .getSingle();
    expect(ledgerRefund.amountMinor, 3000);
    final refund = await (database.select(database.financialTransactions)
          ..where(
            (row) => row.transactionType.equals('order_cancelled_refund'),
          ))
        .getSingle();
    expect(refund.amountMinor, -3000);
    expect(refund.referenceId, id);
  });

  test('cancelling a draft order writes no stock or ledger entries', () async {
    await stock(variantA, 10);
    final id = await create();

    expect(await move(id, OrderStatus.cancelled), isA<Success<void>>());
    expect(await onHand(variantA), 10);
    expect(await customerBalance(), 0);
  });

  test('confirming without enough stock rolls everything back', () async {
    await stock(variantA, 1);
    final id = await create();

    final result = await move(id, OrderStatus.confirmed);
    expect(result, isA<FailureResult<void>>());
    expect((await orderRow(id)).status, OrderStatus.draft.code);
    expect(await onHand(variantA), 1);
    expect(await customerBalance(), 0);
  });

  test('status steps cannot be skipped', () async {
    await stock(variantA, 10);
    final id = await create();

    final result = await move(id, OrderStatus.completed);
    expect(result, isA<FailureResult<void>>());
    expect((await orderRow(id)).status, OrderStatus.draft.code);
  });

  test('staff without discount permission cannot change the price', () async {
    final result = await orders.createOrder(
      organizationId: org,
      userId: employee,
      draft: draft(key: 'staff-price', price: 4000),
    );
    expect(result, isA<FailureResult<String>>());
    expect(
      (result as FailureResult<String>).failure,
      isA<PermissionFailure>(),
    );
    expect(await database.select(database.orders).get(), isEmpty);
  });

  test('staff without discount permission cannot add an order discount',
      () async {
    final result = await orders.createOrder(
      organizationId: org,
      userId: employee,
      draft: draft(key: 'staff-discount', discount: 500),
    );
    expect(
      (result as FailureResult<String>).failure,
      isA<PermissionFailure>(),
    );
  });

  test('staff can record an order at the list price', () async {
    final id = await create(
      user: employee,
      input: draft(key: 'staff-list-price'),
    );
    expect((await orderRow(id)).totalMinor, 12000);
  });

  test('owner can record a negotiated price', () async {
    final id = await create(input: draft(key: 'owner-price', price: 4500));
    expect((await orderRow(id)).subtotalMinor, 9000);
  });

  test('staff cannot record orders in an unassigned branch', () async {
    final result = await orders.createOrder(
      organizationId: org,
      userId: employee,
      draft: draft(key: 'staff-branch', branchId: secondBranch),
    );
    expect(
      (result as FailureResult<String>).failure,
      isA<PermissionFailure>(),
    );
    expect(await database.select(database.orders).get(), isEmpty);
  });
}
