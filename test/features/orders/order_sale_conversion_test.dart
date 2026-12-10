@Tags(['database'])
library;

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zaymax/core/database/app_database.dart';
import 'package:zaymax/core/utils/result.dart';
import 'package:zaymax/features/inventory/data/inventory_repository_impl.dart';
import 'package:zaymax/features/inventory/domain/entities/inventory_entities.dart';
import 'package:zaymax/features/orders/data/order_repository_impl.dart';
import 'package:zaymax/features/orders/domain/entities/order_entities.dart';

/// Completing an order must produce exactly one sale, so revenue reporting
/// has a single source of truth. Run with `flutter test --tags database`.
void main() {
  late AppDatabase database;
  late OrderRepositoryImpl orders;
  late InventoryRepositoryImpl inventory;

  const org = 'org-1';
  const owner = 'user-owner';
  const branch = 'branch-main';
  const variantA = 'variant-a';
  const customer = 'customer-1';

  Future<void> stock(int quantity) => inventory.applyAdjustment(
        organizationId: org,
        userId: owner,
        deviceId: 'device-1',
        draft: const StockAdjustmentDraft(
          branchId: branch,
          variantId: variantA,
          countedQuantity: 0,
          reason: 'Opening',
        ).copyWithQuantity(quantity),
      );

  Future<Result<void>> move(String orderId, OrderStatus status) =>
      orders.transition(
        organizationId: org,
        userId: owner,
        deviceId: 'device-1',
        orderId: orderId,
        status: status,
      );

  Future<String> createOrder({
    int quantity = 2,
    int price = 5000,
    int discount = 0,
    int fee = 2000,
    String key = 'order-1',
  }) async {
    final result = await orders.createOrder(
      organizationId: org,
      userId: owner,
      draft: OrderDraft(
        branchId: branch,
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
      ),
    );
    return (result as Success<String>).value;
  }

  /// draft -> confirmed -> preparing -> ready
  Future<void> advanceToReady(String id) async {
    await move(id, OrderStatus.confirmed);
    await move(id, OrderStatus.preparing);
    await move(id, OrderStatus.ready);
  }

  Future<void> payInFull(String id) async {
    final order = await (database.select(database.orders)
          ..where((t) => t.id.equals(id)))
        .getSingle();
    await orders.recordPayment(
      organizationId: org,
      userId: owner,
      orderId: id,
      amountMinor: order.totalMinor - order.amountPaidMinor,
    );
  }

  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    orders = OrderRepositoryImpl(database);
    inventory = InventoryRepositoryImpl(database);

    await database.into(database.users).insert(
          UsersCompanion.insert(
            id: owner,
            username: 'owner',
            displayName: 'Owner',
            passwordHash: 'x',
          ),
        );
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
    await database.into(database.branches).insert(
          BranchesCompanion.insert(
            id: branch,
            organizationId: org,
            name: 'Main',
            isMain: const Value(true),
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
    await inventory.applyAdjustment(
      organizationId: org,
      userId: owner,
      deviceId: 'device-1',
      draft: const StockAdjustmentDraft(
        branchId: branch,
        variantId: variantA,
        countedQuantity: 20,
        reason: 'Opening',
      ),
    );
  });

  tearDown(() => database.close());

  test('an unpaid order cannot be completed', () async {
    final id = await createOrder();
    await advanceToReady(id);

    final result = await move(id, OrderStatus.completed);
    expect(result, isA<FailureResult<void>>());
    expect(await database.select(database.sales).get(), isEmpty);

    final order = await (database.select(database.orders)
          ..where((t) => t.id.equals(id)))
        .getSingle();
    expect(order.status, OrderStatus.ready.code);
  });

  test('completing a paid order writes one sale with matching totals',
      () async {
    final id = await createOrder();
    await advanceToReady(id);
    await payInFull(id);

    expect(await move(id, OrderStatus.completed), isA<Success<void>>());

    final sales = await database.select(database.sales).get();
    expect(sales, hasLength(1));
    final sale = sales.single;
    expect(sale.idempotencyKey, 'order:$id');
    expect(sale.branchId, branch);
    expect(sale.customerId, customer);
    // subtotal 10,000 + delivery 2,000 = 12,000 total, fully paid.
    expect(sale.totalMinor, 12000);
    expect(sale.subtotalMinor, 12000);
    expect(sale.amountPaidMinor, 12000);
    expect(sale.changeMinor, 0);

    final payments = await database.select(database.salePayments).get();
    expect(payments, hasLength(1));
    expect(payments.single.amountMinor, 12000);
  });

  test('sale items snapshot the cost price at completion', () async {
    final id = await createOrder(fee: 0);
    await advanceToReady(id);
    await payInFull(id);
    await move(id, OrderStatus.completed);

    final items = await database.select(database.saleItems).get();
    expect(items, hasLength(1));
    expect(items.single.unitCostMinor, 3000);
    expect(items.single.unitPriceMinor, 5000);
    expect(items.single.quantity, 2);
  });

  test('a delivery fee becomes its own sale line', () async {
    final id = await createOrder();
    await advanceToReady(id);
    await payInFull(id);
    await move(id, OrderStatus.completed);

    final items = await database.select(database.saleItems).get();
    final fee = items.where((item) => item.sku == 'DELIVERY');
    expect(fee, hasLength(1));
    expect(fee.single.lineTotalMinor, 2000);
    expect(fee.single.unitCostMinor, 0);
  });

  test('an order discount is recorded as a sale discount', () async {
    final id = await createOrder(discount: 1500);
    await advanceToReady(id);
    await payInFull(id);
    await move(id, OrderStatus.completed);

    final discounts = await database.select(database.saleDiscounts).get();
    expect(discounts, hasLength(1));
    expect(discounts.single.amountMinor, 1500);
    expect(discounts.single.discountType, 'fixed');

    final sale = await database.select(database.sales).getSingle();
    // 10,000 - 1,500 + 2,000 delivery = 10,500
    expect(sale.totalMinor, 10500);
    expect(sale.discountMinor, 1500);
  });

  test('completion does not write a second stock movement', () async {
    final id = await createOrder();
    await advanceToReady(id);
    await payInFull(id);

    final before = (await database.select(database.stockMovements).get()).length;
    await move(id, OrderStatus.completed);
    final after = (await database.select(database.stockMovements).get()).length;

    expect(after, before);
    final level = await (database.select(database.inventoryLevels)
          ..where((t) => t.productVariantId.equals(variantA)))
        .getSingle();
    expect(level.quantityOnHand, 18);
  });

  test('a completed order cannot be completed again', () async {
    final id = await createOrder();
    await advanceToReady(id);
    await payInFull(id);
    await move(id, OrderStatus.completed);

    final second = await move(id, OrderStatus.completed);
    expect(second, isA<FailureResult<void>>());
    expect(await database.select(database.sales).get(), hasLength(1));
  });
}

extension on StockAdjustmentDraft {
  StockAdjustmentDraft copyWithQuantity(int quantity) => StockAdjustmentDraft(
        branchId: branchId,
        variantId: variantId,
        countedQuantity: quantity,
        reason: reason,
      );
}
