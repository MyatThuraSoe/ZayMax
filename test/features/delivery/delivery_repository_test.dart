@Tags(['database'])
library;

import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zaymax/core/database/app_database.dart';
import 'package:zaymax/core/errors/app_failure.dart';
import 'package:zaymax/core/utils/result.dart';
import 'package:zaymax/features/delivery/data/delivery_repository_impl.dart';
import 'package:zaymax/features/delivery/domain/entities/delivery_entities.dart';
import 'package:zaymax/features/inventory/data/inventory_repository_impl.dart';
import 'package:zaymax/features/inventory/domain/entities/inventory_entities.dart';
import 'package:zaymax/features/orders/data/order_repository_impl.dart';
import 'package:zaymax/features/orders/domain/entities/order_entities.dart';

/// Run with `flutter test --tags database`.
void main() {
  late AppDatabase database;
  late OrderRepositoryImpl orders;
  late DeliveryRepositoryImpl deliveries;
  late InventoryRepositoryImpl inventory;

  const org = 'org-1';
  const owner = 'user-owner';
  const employee = 'user-employee';
  const branch = 'branch-main';
  const secondBranch = 'branch-second';
  const variantA = 'variant-a';

  DeliveryDraft deliveryDraft(String orderId) => DeliveryDraft(
        orderId: orderId,
        recipientName: 'Ko Aung',
        recipientPhone: '09-123456',
        deliveryAddress: 'No. 5, Yangon',
        courierName: 'Royal Express',
        feeMinor: 2000,
      );

  Future<String> createOrder({String key = 'order-1'}) async {
    final result = await orders.createOrder(
      organizationId: org,
      userId: owner,
      draft: OrderDraft(
        branchId: branch,
        source: OrderSource.messenger,
        lines: const [
          OrderLineDraft(
            variantId: variantA,
            quantity: 2,
            unitPriceMinor: 5000,
          ),
        ],
        deliveryFeeMinor: 2000,
        idempotencyKey: key,
      ),
    );
    return (result as Success<String>).value;
  }

  Future<String> confirmedOrder({String key = 'order-1'}) async {
    final id = await createOrder(key: key);
    await orders.transition(
      organizationId: org,
      userId: owner,
      deviceId: 'device-1',
      orderId: id,
      status: OrderStatus.confirmed,
    );
    return id;
  }

  Future<String> createDelivery(String orderId, {String user = owner}) async {
    final result = await deliveries.createDelivery(
      organizationId: org,
      userId: user,
      draft: deliveryDraft(orderId),
    );
    return (result as Success<String>).value;
  }

  Future<Result<void>> setStatus(String id, DeliveryStatus status) =>
      deliveries.setStatus(
        organizationId: org,
        userId: owner,
        deliveryId: id,
        status: status,
      );

  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    orders = OrderRepositoryImpl(database);
    deliveries = DeliveryRepositoryImpl(database);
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
    // The employee is assigned only to the second branch.
    await database.into(database.memberBranches).insert(
          const MemberBranchRow(
            membershipId: 'membership-employee',
            branchId: secondBranch,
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

  test('a delivery copies the order items as a snapshot', () async {
    final orderId = await confirmedOrder();
    final deliveryId = await createDelivery(orderId);

    final items = await database.select(database.deliveryItems).get();
    expect(items, hasLength(1));
    expect(items.single.quantity, 2);
    expect(items.single.sku, 'BAS-0001');

    final note = await deliveries.deliveryNote(
      organizationId: org,
      deliveryId: deliveryId,
    );
    expect(note, isNotNull);
    expect(note!.orderTotalMinor, 12000);
    expect(note.balanceDueMinor, 12000);
    expect(note.lines, hasLength(1));
  });

  test('an order can have only one delivery', () async {
    final orderId = await confirmedOrder();
    final first = await createDelivery(orderId);
    final second = await createDelivery(orderId);

    expect(second, first);
    expect(await database.select(database.deliveries).get(), hasLength(1));
  });

  test('a draft order cannot be delivered', () async {
    final orderId = await createOrder(key: 'draft-order');
    final result = await deliveries.createDelivery(
      organizationId: org,
      userId: owner,
      draft: deliveryDraft(orderId),
    );

    expect(result, isA<FailureResult<String>>());
    expect(await database.select(database.deliveries).get(), isEmpty);
  });

  test('a cancelled order cannot be delivered', () async {
    final orderId = await confirmedOrder();
    await orders.transition(
      organizationId: org,
      userId: owner,
      deviceId: 'device-1',
      orderId: orderId,
      status: OrderStatus.cancelled,
    );

    final result = await deliveries.createDelivery(
      organizationId: org,
      userId: owner,
      draft: deliveryDraft(orderId),
    );
    expect(result, isA<FailureResult<String>>());
  });

  test('a failed delivery can be dispatched again', () async {
    final orderId = await confirmedOrder();
    final id = await createDelivery(orderId);

    expect(
      await setStatus(id, DeliveryStatus.dispatched),
      isA<Success<void>>(),
    );
    expect(await setStatus(id, DeliveryStatus.failed), isA<Success<void>>());
    expect(
      await setStatus(id, DeliveryStatus.dispatched),
      isA<Success<void>>(),
    );
    expect(
      await setStatus(id, DeliveryStatus.delivered),
      isA<Success<void>>(),
    );

    final row = await database.select(database.deliveries).getSingle();
    expect(row.status, DeliveryStatus.delivered.code);
    expect(row.deliveredAt, isNotNull);
  });

  test('a delivered shipment is terminal', () async {
    final orderId = await confirmedOrder();
    final id = await createDelivery(orderId);
    await setStatus(id, DeliveryStatus.dispatched);
    await setStatus(id, DeliveryStatus.delivered);

    final result = await setStatus(id, DeliveryStatus.failed);
    expect(result, isA<FailureResult<void>>());
    final row = await database.select(database.deliveries).getSingle();
    expect(row.status, DeliveryStatus.delivered.code);
  });

  test('pending cannot jump straight to delivered', () async {
    final orderId = await confirmedOrder();
    final id = await createDelivery(orderId);

    final result = await setStatus(id, DeliveryStatus.delivered);
    expect(result, isA<FailureResult<void>>());
  });

  test('staff cannot create a delivery for another branch order', () async {
    final orderId = await confirmedOrder();
    final result = await deliveries.createDelivery(
      organizationId: org,
      userId: employee,
      draft: deliveryDraft(orderId),
    );

    expect(result, isA<FailureResult<String>>());
    expect(
      (result as FailureResult<String>).failure,
      isA<PermissionFailure>(),
    );
    expect(await database.select(database.deliveries).get(), isEmpty);
  });

  test('incomplete recipient details are rejected', () async {
    final orderId = await confirmedOrder();
    final result = await deliveries.createDelivery(
      organizationId: org,
      userId: owner,
      draft: DeliveryDraft(
        orderId: orderId,
        recipientName: '  ',
        recipientPhone: '09-123456',
        deliveryAddress: 'No. 5',
      ),
    );

    expect(result, isA<FailureResult<String>>());
    expect(
      (result as FailureResult<String>).failure,
      isA<ValidationFailure>(),
    );
  });
}
