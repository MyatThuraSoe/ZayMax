@Tags(['database'])
library;

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zaymax/core/database/app_database.dart';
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
    await database.into(database.branches).insert(
          BranchesCompanion.insert(
            id: branchId,
            organizationId: organizationId,
            name: 'Main',
            isMain: const Value(true),
          ),
        );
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

  Future<String> createPurchase(String key) async {
    final result = await purchases.createPurchase(
      organizationId: organizationId,
      userId: userId,
      deviceId: 'device-1',
      draft: PurchaseDraft(
        branchId: branchId,
        supplierId: supplierId,
        lines: const [
          PurchaseLineDraft(
            variantId: variantId,
            quantity: 4,
            unitCostMinor: 3000,
          ),
        ],
        idempotencyKey: key,
      ),
    );
    expect(result, isA<Success<String>>());
    return (result as Success<String>).value;
  }

  test('receiving writes stock and an append-only purchase movement', () async {
    final purchaseId = await createPurchase('po-receive');
    final result = await purchases.receivePurchase(
      organizationId: organizationId,
      userId: userId,
      deviceId: 'device-1',
      purchaseId: purchaseId,
    );
    expect(result, isA<Success<void>>());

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
      ),
    );
    expect(result, isA<FailureResult<String>>());
    expect(await database.select(database.purchasePayments).get(), isEmpty);
  });
}
