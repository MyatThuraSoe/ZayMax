@Tags(['database'])
library;

import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zaymax/core/database/app_database.dart';
import 'package:zaymax/core/errors/app_failure.dart';
import 'package:zaymax/core/utils/result.dart';
import 'package:zaymax/features/inventory/domain/entities/inventory_entities.dart';
import 'package:zaymax/features/purchases/data/purchase_repository_impl.dart';
import 'package:zaymax/features/purchases/domain/entities/purchase_entities.dart';

void main() {
  late AppDatabase database;
  late PurchaseRepositoryImpl purchases;

  const organizationId = 'org-1';
  const userId = 'user-1';
  const branchId = 'branch-1';
  const secondBranchId = 'branch-2';
  const supplierId = 'supplier-1';
  const variantId = 'variant-1';

  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    purchases = PurchaseRepositoryImpl(database);
    await database.into(database.users).insert(
          UsersCompanion.insert(
            id: userId,
            username: 'owner',
            displayName: 'Owner',
            passwordHash: 'x',
          ),
        );
    await database.into(database.organizations).insert(
          OrganizationsCompanion.insert(
            id: organizationId,
            name: 'Shop',
            ownerUserId: userId,
          ),
        );
    await database.into(database.memberships).insert(
          MembershipsCompanion.insert(
            id: 'membership-owner',
            userId: userId,
            organizationId: organizationId,
            isOwner: const Value(true),
          ),
        );
    for (final entry in <(String, bool)>[
      (branchId, true),
      (secondBranchId, false),
    ]) {
      await database.into(database.branches).insert(
            BranchesCompanion.insert(
              id: entry.$1,
              organizationId: organizationId,
              name: entry.$2 ? 'Main' : 'Second',
              isMain: Value(entry.$2),
            ),
          );
    }
    await database.into(database.suppliers).insert(
          SuppliersCompanion.insert(
            id: supplierId,
            organizationId: organizationId,
            name: 'Acme',
          ),
        );
    await database.into(database.units).insert(
          UnitsCompanion.insert(
            id: 'unit-1',
            organizationId: organizationId,
            name: 'Piece',
            symbol: 'pcs',
          ),
        );
    await database.into(database.products).insert(
          ProductsCompanion.insert(
            id: 'product-1',
            organizationId: organizationId,
            name: 'T-Shirt',
            unitId: 'unit-1',
          ),
        );
    await database.into(database.productVariants).insert(
          ProductVariantsCompanion.insert(
            id: variantId,
            organizationId: organizationId,
            productId: 'product-1',
            sku: 'TS-1',
            costPriceMinor: 3000,
            sellingPriceMinor: 5000,
          ),
        );
  });

  tearDown(() => database.close());

  Future<String> createPurchase(
    String key, {
    String supplier = supplierId,
    String user = userId,
    int quantity = 4,
    int unitCostMinor = 3000,
  }) async {
    final result = await purchases.createPurchase(
      organizationId: organizationId,
      userId: user,
      deviceId: 'device-1',
      draft: PurchaseDraft(
        branchId: branchId,
        supplierId: supplier,
        lines: [
          PurchaseLineDraft(
            variantId: variantId,
            quantity: quantity,
            unitCostMinor: unitCostMinor,
          ),
        ],
        idempotencyKey: key,
      ),
    );
    expect(result, isA<Success<String>>());
    return (result as Success<String>).value;
  }

  Future<void> receive(String purchaseId) async {
    final result = await purchases.receivePurchase(
      organizationId: organizationId,
      userId: userId,
      deviceId: 'device-1',
      purchaseId: purchaseId,
    );
    expect(result, isA<Success<void>>());
  }

  Future<void> receiveItems(String purchaseId, int quantity) async {
    final result = await purchases.receivePurchaseItems(
      organizationId: organizationId,
      userId: userId,
      deviceId: 'device-1',
      draft: PurchaseReceiveDraft(
        purchaseId: purchaseId,
        lines: [
          PurchaseReceiveLineDraft(variantId: variantId, quantity: quantity),
        ],
        idempotencyKey: 'receive-$purchaseId-$quantity',
      ),
    );
    expect(result, isA<Success<void>>());
  }

  test('supplier profiles can be edited, deactivated, and restored', () async {
    final created = await purchases.createSupplier(
      organizationId: organizationId,
      userId: userId,
      name: '  North Supply  ',
      contactName: 'Alex',
      phone: '555-0101',
      email: 'orders@example.test',
      address: '1 Market Road',
    );
    expect(created, isA<Success<String>>());
    final supplierId = (created as Success<String>).value;
    await createPurchase('supplier-history', supplier: supplierId);

    expect(
      await purchases.updateSupplier(
        organizationId: organizationId,
        userId: userId,
        supplierId: supplierId,
        name: 'North Supply Ltd',
        contactName: 'Morgan',
        phone: '555-0102',
        email: 'sales@example.test',
        address: '2 Market Road',
      ),
      isA<Success<void>>(),
    );
    expect(
      await purchases.setSupplierActive(
        organizationId: organizationId,
        userId: userId,
        supplierId: supplierId,
        isActive: false,
      ),
      isA<Success<void>>(),
    );

    final activeSuppliers =
        await purchases.watchSuppliers(organizationId: organizationId).first;
    expect(activeSuppliers.any((row) => row.id == supplierId), isFalse);
    final inactivePurchase = await purchases.createPurchase(
      organizationId: organizationId,
      userId: userId,
      deviceId: 'device-1',
      draft: PurchaseDraft(
        branchId: branchId,
        supplierId: supplierId,
        lines: const [
          PurchaseLineDraft(
            variantId: variantId,
            quantity: 1,
            unitCostMinor: 3000,
          ),
        ],
        idempotencyKey: 'inactive-supplier-purchase',
      ),
    );
    expect(inactivePurchase, isA<FailureResult<String>>());
    final inactive = await purchases
        .watchSuppliers(organizationId: organizationId, includeInactive: true)
        .first;
    final archivedSupplier =
        inactive.singleWhere((row) => row.id == supplierId);
    expect(archivedSupplier.name, 'North Supply Ltd');
    expect(archivedSupplier.contactName, 'Morgan');
    expect(archivedSupplier.phone, '555-0102');
    expect(archivedSupplier.email, 'sales@example.test');
    expect(archivedSupplier.address, '2 Market Road');
    expect(archivedSupplier.isActive, isFalse);
    expect(archivedSupplier.purchaseCount, 1);
    expect(archivedSupplier.totalPurchasedMinor, 12000);

    final historicalPurchase =
        await database.select(database.purchases).getSingle();
    expect(historicalPurchase.supplierId, supplierId);

    expect(
      await purchases.setSupplierActive(
        organizationId: organizationId,
        userId: userId,
        supplierId: supplierId,
        isActive: true,
      ),
      isA<Success<void>>(),
    );
    expect(
      (await purchases.watchSuppliers(organizationId: organizationId).first)
          .singleWhere((row) => row.id == supplierId)
          .isActive,
      isTrue,
    );
  });

  test('supplier management rejects users without purchase permission',
      () async {
    await database.into(database.users).insert(
          UsersCompanion.insert(
            id: 'outsider',
            username: 'outsider',
            displayName: 'Outsider',
            passwordHash: 'x',
          ),
        );
    final result = await purchases.createSupplier(
      organizationId: organizationId,
      userId: 'outsider',
      name: 'Unauthorized Supplier',
    );

    expect(result, isA<FailureResult<String>>());
    final suppliers = await database.select(database.suppliers).get();
    expect(suppliers, hasLength(1));
    expect(suppliers.single.name, 'Acme');
    expect(
      await purchases.updateSupplier(
        organizationId: organizationId,
        userId: 'outsider',
        supplierId: supplierId,
        name: 'Changed by outsider',
      ),
      isA<FailureResult<void>>(),
    );
    expect(
      await purchases.setSupplierActive(
        organizationId: organizationId,
        userId: 'outsider',
        supplierId: supplierId,
        isActive: false,
      ),
      isA<FailureResult<void>>(),
    );
    final supplier = await (database.select(database.suppliers)
          ..where((row) => row.id.equals(supplierId)))
        .getSingle();
    expect(supplier.name, 'Acme');
    expect(supplier.isActive, isTrue);
  });

  test('receiving writes stock and an append-only purchase movement', () async {
    final purchaseId = await createPurchase('po-receive');
    await receive(purchaseId);

    final level = await database.select(database.inventoryLevels).getSingle();
    expect(level.quantityOnHand, 4);
    final movement = await database.select(database.stockMovements).getSingle();
    expect(movement.movementType, StockMovementType.purchaseReceived.code);
    expect(movement.quantityDelta, 4);
    expect(movement.referenceId, purchaseId);
    final row = await (database.select(database.purchases)
          ..where((table) => table.id.equals(purchaseId)))
        .getSingle();
    expect(row.status, 'received');
  });

  test('full receipt applies weighted-average cost and records the change',
      () async {
    final firstPurchase = await createPurchase(
      'po-cost-base',
      quantity: 4,
      unitCostMinor: 3000,
    );
    await receive(firstPurchase);
    final secondPurchase = await createPurchase(
      'po-cost-update',
      quantity: 2,
      unitCostMinor: 6000,
    );
    await receive(secondPurchase);

    final variant = await (database.select(database.productVariants)
          ..where((row) => row.id.equals(variantId)))
        .getSingle();
    expect(variant.costPriceMinor, 4000);
    final changes = await database.select(database.productPriceChanges).get();
    expect(changes, hasLength(1));
    expect(changes.single.oldCostMinor, 3000);
    expect(changes.single.newCostMinor, 4000);
    expect(changes.single.oldSellingPriceMinor, 5000);
    expect(changes.single.newSellingPriceMinor, 5000);
    expect(changes.single.changedBy, userId);
    expect(changes.single.reason, contains('weighted-average'));
  });

  test('partial receipt updates weighted-average cost and records the change',
      () async {
    final firstPurchase = await createPurchase(
      'po-partial-cost-base',
      quantity: 4,
      unitCostMinor: 3000,
    );
    await receive(firstPurchase);
    final secondPurchase = await createPurchase(
      'po-partial-cost-update',
      quantity: 4,
      unitCostMinor: 6000,
    );
    await receiveItems(secondPurchase, 2);

    final variant = await (database.select(database.productVariants)
          ..where((row) => row.id.equals(variantId)))
        .getSingle();
    expect(variant.costPriceMinor, 4000);
    expect(
      (await database.select(database.inventoryLevels).getSingle())
          .quantityOnHand,
      6,
    );
    final purchaseItem = await (database.select(database.purchaseItems)
          ..where((row) => row.purchaseId.equals(secondPurchase)))
        .getSingle();
    expect(purchaseItem.quantityReceived, 2);
    final changes = await database.select(database.productPriceChanges).get();
    expect(changes, hasLength(1));
    expect(changes.single.oldCostMinor, 3000);
    expect(changes.single.newCostMinor, 4000);

    await receive(secondPurchase);
    final fullyReceivedVariant =
        await (database.select(database.productVariants)
              ..where((row) => row.id.equals(variantId)))
            .getSingle();
    expect(fullyReceivedVariant.costPriceMinor, 4500);
    expect(
      (await database.select(database.inventoryLevels).getSingle())
          .quantityOnHand,
      8,
    );
    final fullyReceivedItem = await (database.select(database.purchaseItems)
          ..where((row) => row.purchaseId.equals(secondPurchase)))
        .getSingle();
    expect(fullyReceivedItem.quantityReceived, 4);
    final receiptEvents = await (database.select(database.purchaseReceiptEvents)
          ..where((row) => row.purchaseId.equals(secondPurchase)))
        .get();
    expect(receiptEvents.fold<int>(0, (sum, event) => sum + event.quantity), 4);
  });

  test('repeating a purchase key returns one purchase', () async {
    final first = await createPurchase('po-idempotent');
    final second = await createPurchase('po-idempotent');
    expect(second, first);
    expect(await database.select(database.purchases).get(), hasLength(1));
  });

  test('payment above the balance is rejected without a payment row', () async {
    final purchaseId = await createPurchase('po-payment');
    final result = await purchases.addPayment(
      organizationId: organizationId,
      userId: userId,
      draft: PurchasePaymentDraft(
        purchaseId: purchaseId,
        amountMinor: 12001,
        idempotencyKey: 'payment-too-large',
      ),
    );
    expect(result, isA<FailureResult<String>>());
    expect(await database.select(database.purchasePayments).get(), isEmpty);
  });

  test('purchase detail reports received and supplier-returned quantities',
      () async {
    final purchaseId = await createPurchase('po-return');
    await receive(purchaseId);
    final higherCostPurchase = await createPurchase(
      'po-higher-cost',
      quantity: 2,
      unitCostMinor: 5000,
    );
    await receive(higherCostPurchase);

    final returned = await purchases.returnToSupplier(
      organizationId: organizationId,
      userId: userId,
      deviceId: 'device-1',
      draft: SupplierReturnDraft(
        purchaseId: purchaseId,
        branchId: branchId,
        supplierId: supplierId,
        lines: const [
          SupplierReturnLineDraft(
            variantId: variantId,
            quantity: 2,
            unitCostMinor: 3000,
          ),
        ],
        reason: 'Damaged cartons',
        idempotencyKey: 'supplier-return-1',
      ),
    );
    expect(returned, isA<Success<String>>());

    final detail = await purchases.purchaseDetail(
      organizationId: organizationId,
      purchaseId: purchaseId,
    );
    expect(detail, isNotNull);
    expect(detail!.lines, hasLength(1));
    expect(detail.lines.single.quantityReceived, 4);
    expect(detail.lines.single.quantityReturned, 2);
    expect(detail.lines.single.returnableQuantity, 2);

    final level = await database.select(database.inventoryLevels).getSingle();
    expect(level.quantityOnHand, 4);
    final movements = await database.select(database.stockMovements).get();
    expect(movements, hasLength(3));
    expect(movements.last.movementType, StockMovementType.supplierReturn.code);
    expect(movements.last.quantityDelta, -2);
    final returnedItem =
        await database.select(database.supplierReturnItems).getSingle();
    expect(returnedItem.unitCostMinor, 3667);
    expect(returnedItem.lineTotalMinor, 7334);
    final supplierReturn =
        await database.select(database.supplierReturns).getSingle();
    expect(supplierReturn.totalMinor, 6000);
  });

  test('supplier over-return is rejected and leaves stock unchanged', () async {
    final purchaseId = await createPurchase('po-over-return');
    await receive(purchaseId);

    final result = await purchases.returnToSupplier(
      organizationId: organizationId,
      userId: userId,
      deviceId: 'device-1',
      draft: SupplierReturnDraft(
        purchaseId: purchaseId,
        branchId: branchId,
        supplierId: supplierId,
        lines: const [
          SupplierReturnLineDraft(
            variantId: variantId,
            quantity: 5,
            unitCostMinor: 3000,
          ),
        ],
        reason: 'Too many',
        idempotencyKey: 'supplier-return-too-many',
      ),
    );

    expect(result, isA<FailureResult<String>>());
    expect(await database.select(database.supplierReturns).get(), isEmpty);
    expect(
      (await database.select(database.inventoryLevels).getSingle())
          .quantityOnHand,
      4,
    );
  });

  test('supplier watch aggregates purchase and return totals', () async {
    final firstPurchase = await createPurchase('supplier-summary-1');
    await createPurchase('supplier-summary-2');
    final payment = await purchases.addPayment(
      organizationId: organizationId,
      userId: userId,
      draft: PurchasePaymentDraft(
        purchaseId: firstPurchase,
        amountMinor: 2500,
        idempotencyKey: 'supplier-summary-payment',
      ),
    );
    expect(payment, isA<Success<void>>());
    await database.into(database.supplierReturns).insert(
          SupplierReturnsCompanion.insert(
            id: 'supplier-summary-return',
            organizationId: organizationId,
            branchId: branchId,
            supplierId: supplierId,
            returnNumber: 'RET-SUMMARY',
            totalMinor: 500,
            reason: 'Damaged',
            idempotencyKey: 'supplier-summary-return-key',
            createdBy: userId,
          ),
        );

    final summaries = await purchases
        .watchSuppliers(organizationId: organizationId, query: ' acme ')
        .first;

    expect(summaries, hasLength(1));
    expect(summaries.single.purchaseCount, 2);
    expect(summaries.single.totalPurchasedMinor, 24000);
    expect(summaries.single.amountPaidMinor, 2500);
    expect(summaries.single.returnedMinor, 500);
  });

  test('draft purchase can be closed short after partial receipt', () async {
    final purchaseId = await createPurchase('po-short-close');
    await receiveItems(purchaseId, 2);

    final closeDraft = PurchaseCloseDraft(
      purchaseId: purchaseId,
      reason: 'Supplier cancelled remaining units',
      idempotencyKey: 'close-po-short-close-real-$purchaseId',
    );
    final close = await purchases.closePurchaseShort(
      organizationId: organizationId,
      userId: userId,
      deviceId: 'device-1',
      draft: closeDraft,
    );
    expect(close, isA<Success<void>>());

    final row = await (database.select(database.purchases)
          ..where((table) => table.id.equals(purchaseId)))
        .getSingle();
    expect(row.status, 'closed_short');
    expect(row.subtotalMinor, 6000);
    expect(row.totalMinor, 6000);
    expect(row.note, contains('Supplier cancelled remaining units'));

    final item = await (database.select(database.purchaseItems)
          ..where((table) => table.purchaseId.equals(purchaseId)))
        .getSingle();
    expect(item.quantityReceived, 2);
    expect(
      (await database.select(database.inventoryLevels).getSingle())
          .quantityOnHand,
      2,
    );

    final repeat = await purchases.closePurchaseShort(
      organizationId: organizationId,
      userId: userId,
      deviceId: 'device-1',
      draft: closeDraft,
    );
    expect(repeat, isA<Success<void>>());
    expect(await database.select(database.stockMovements).get(), hasLength(1));
    expect(
      await database.select(database.purchaseReceiptEvents).get(),
      hasLength(1),
    );
    final auditEvents = await (database.select(database.auditEvents)
          ..where((row) => row.action.equals('purchase.closed_short')))
        .get();
    expect(auditEvents, hasLength(1));
    expect(auditEvents.single.entityId, purchaseId);

    final detail = await purchases.purchaseDetail(
      organizationId: organizationId,
      purchaseId: purchaseId,
    );
    expect(detail!.status, 'closed_short');
    expect(detail.closeReason, 'Supplier cancelled remaining units');
  });

  test('short close requires a reason and blocks future receipts', () async {
    final purchaseId = await createPurchase('po-no-close-reason');
    await receiveItems(purchaseId, 1);

    final blank = await purchases.closePurchaseShort(
      organizationId: organizationId,
      userId: userId,
      deviceId: 'device-1',
      draft: PurchaseCloseDraft(
        purchaseId: purchaseId,
        reason: '   ',
        idempotencyKey: 'blank-close',
      ),
    );
    expect(blank, isA<FailureResult<void>>());

    final close = await purchases.closePurchaseShort(
      organizationId: organizationId,
      userId: userId,
      deviceId: 'device-1',
      draft: PurchaseCloseDraft(
        purchaseId: purchaseId,
        reason: 'No remaining stock',
        idempotencyKey: 'close-no-remainder',
      ),
    );
    expect(close, isA<Success<void>>());

    final result = await purchases.receivePurchaseItems(
      organizationId: organizationId,
      userId: userId,
      deviceId: 'device-1',
      draft: PurchaseReceiveDraft(
        purchaseId: purchaseId,
        lines: const [
          PurchaseReceiveLineDraft(variantId: variantId, quantity: 1),
        ],
        idempotencyKey: 'receive-after-close',
      ),
    );
    expect(result, isA<FailureResult<void>>());
    expect(
      (await database.select(database.inventoryLevels).getSingle())
          .quantityOnHand,
      1,
    );
  });

  test('employee cannot close a purchase in an unassigned branch', () async {
    const employee = 'employee-close';
    await database.into(database.users).insert(
          UsersCompanion.insert(
            id: employee,
            username: 'employee-close',
            displayName: 'Employee Close',
            passwordHash: 'x',
          ),
        );
    await database.into(database.memberships).insert(
          MembershipsCompanion.insert(
            id: 'membership-employee-close',
            userId: employee,
            organizationId: organizationId,
          ),
        );
    await database.into(database.memberBranches).insert(
          const MemberBranchRow(
            membershipId: 'membership-employee-close',
            branchId: secondBranchId,
          ),
        );

    final purchaseId = await createPurchase('po-close-permission');
    await receiveItems(purchaseId, 1);
    final result = await purchases.closePurchaseShort(
      organizationId: organizationId,
      userId: employee,
      deviceId: 'device-1',
      draft: PurchaseCloseDraft(
        purchaseId: purchaseId,
        reason: 'Cancelled',
        idempotencyKey: 'employee-close-idempotent',
      ),
    );
    expect(result, isA<FailureResult<void>>());
  });

  test('employee cannot create a purchase in an unassigned branch', () async {
    const employee = 'employee-1';
    await database.into(database.users).insert(
          UsersCompanion.insert(
            id: employee,
            username: 'employee',
            displayName: 'Employee',
            passwordHash: 'x',
          ),
        );
    await database.into(database.memberships).insert(
          MembershipsCompanion.insert(
            id: 'membership-employee',
            userId: employee,
            organizationId: organizationId,
          ),
        );
    await database.into(database.memberBranches).insert(
          const MemberBranchRow(
            membershipId: 'membership-employee',
            branchId: secondBranchId,
          ),
        );

    final result = await purchases.createPurchase(
      organizationId: organizationId,
      userId: employee,
      deviceId: 'device-1',
      draft: const PurchaseDraft(
        branchId: branchId,
        supplierId: supplierId,
        lines: [
          PurchaseLineDraft(
            variantId: variantId,
            quantity: 1,
            unitCostMinor: 3000,
          ),
        ],
        idempotencyKey: 'forbidden-purchase',
      ),
    );

    expect(result, isA<FailureResult<String>>());
    final failure = (result as FailureResult<String>).failure;
    expect(failure, isA<PermissionFailure>());
    expect(await database.select(database.purchases).get(), isEmpty);
  });
}
