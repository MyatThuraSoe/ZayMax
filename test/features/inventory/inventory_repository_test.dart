@Tags(['database'])
library;

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zaymax/core/database/app_database.dart';
import 'package:zaymax/core/utils/result.dart';
import 'package:zaymax/features/inventory/data/inventory_repository_impl.dart';
import 'package:zaymax/features/inventory/domain/entities/inventory_entities.dart';

/// Requires a native sqlite3 library on the test machine. Run with:
/// `flutter test --tags database`. Skipped by `flutter test -x database`.
void main() {
  late AppDatabase database;
  late InventoryRepositoryImpl repository;

  const org = 'org-1';
  const otherOrg = 'org-2';
  const user = 'user-1';
  const mainBranch = 'branch-main';
  const secondBranch = 'branch-2';
  const variant = 'variant-1';

  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    repository = InventoryRepositoryImpl(database);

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
    // BranchAccess refuses any stock mutation from a user without an active
    // membership, so the fixture user must be a real owner of `org`.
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
            id: mainBranch,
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
    await database.into(database.branches).insert(
          BranchesCompanion.insert(
            id: 'other-branch',
            organizationId: otherOrg,
            name: 'Other',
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
            id: variant,
            organizationId: org,
            productId: 'product-1',
            sku: 'BAS-0001',
            costPriceMinor: 3000,
            sellingPriceMinor: 5000,
          ),
        );
  });

  tearDown(() => database.close());

  Future<int> quantity(String branchId) async {
    final row = await (database.select(database.inventoryLevels)
          ..where(
            (t) =>
                t.branchId.equals(branchId) &
                t.productVariantId.equals(variant),
          ))
        .getSingleOrNull();
    return row?.quantityOnHand ?? 0;
  }

  Future<int> movementCount() async {
    final rows = await database.select(database.stockMovements).get();
    return rows.length;
  }

  test('inventory search filters by SKU in SQLite', () async {
    final matches = await repository
        .watchInventory(
          organizationId: org,
          branchId: mainBranch,
          query: 'BAS-0001',
        )
        .first;
    final missing = await repository
        .watchInventory(
          organizationId: org,
          branchId: mainBranch,
          query: 'missing',
        )
        .first;
    expect(matches.map((item) => item.variantId), [variant]);
    expect(missing, isEmpty);
  });

  test('opening count creates a level and one traceable movement', () async {
    final result = await repository.applyAdjustment(
      organizationId: org,
      userId: user,
      deviceId: 'device-1',
      draft: const StockAdjustmentDraft(
        branchId: mainBranch,
        variantId: variant,
        countedQuantity: 20,
        reason: 'Opening balance',
      ),
    );

    expect(result, isA<Success<String>>());
    expect(await quantity(mainBranch), 20);
    expect(await movementCount(), 1);

    final movement = await database.select(database.stockMovements).getSingle();
    expect(movement.movementType, StockMovementType.adjustmentIncrease.code);
    expect(movement.quantityDelta, 20);
    expect(movement.quantityAfter, 20);
    expect(movement.referenceType, 'stock_adjustment');
    expect(movement.createdBy, user);
  });

  test('a count that matches current stock is rejected', () async {
    await repository.applyAdjustment(
      organizationId: org,
      userId: user,
      deviceId: 'device-1',
      draft: const StockAdjustmentDraft(
        branchId: mainBranch,
        variantId: variant,
        countedQuantity: 5,
        reason: 'Opening',
      ),
    );
    final result = await repository.applyAdjustment(
      organizationId: org,
      userId: user,
      deviceId: 'device-1',
      draft: const StockAdjustmentDraft(
        branchId: mainBranch,
        variantId: variant,
        countedQuantity: 5,
        reason: 'Recount',
      ),
    );

    expect(result, isA<FailureResult<String>>());
    expect(await movementCount(), 1);
  });

  test('transfer moves stock atomically between branches', () async {
    await repository.applyAdjustment(
      organizationId: org,
      userId: user,
      deviceId: 'device-1',
      draft: const StockAdjustmentDraft(
        branchId: mainBranch,
        variantId: variant,
        countedQuantity: 10,
        reason: 'Opening',
      ),
    );

    final result = await repository.transferStock(
      organizationId: org,
      userId: user,
      deviceId: 'device-1',
      draft: const StockTransferDraft(
        sourceBranchId: mainBranch,
        destinationBranchId: secondBranch,
        lines: [StockTransferLineDraft(variantId: variant, quantity: 4)],
      ),
    );

    expect(result, isA<Success<String>>());
    expect(await quantity(mainBranch), 6);
    expect(await quantity(secondBranch), 4);
    expect(await movementCount(), 3);
  });

  test('insufficient stock rolls back the whole transfer', () async {
    await repository.applyAdjustment(
      organizationId: org,
      userId: user,
      deviceId: 'device-1',
      draft: const StockAdjustmentDraft(
        branchId: mainBranch,
        variantId: variant,
        countedQuantity: 2,
        reason: 'Opening',
      ),
    );

    final result = await repository.transferStock(
      organizationId: org,
      userId: user,
      deviceId: 'device-1',
      draft: const StockTransferDraft(
        sourceBranchId: mainBranch,
        destinationBranchId: secondBranch,
        lines: [StockTransferLineDraft(variantId: variant, quantity: 5)],
      ),
    );

    expect(result, isA<FailureResult<String>>());
    expect(await quantity(mainBranch), 2);
    expect(await quantity(secondBranch), 0);
    expect(await movementCount(), 1);
    final transfers = await database.select(database.stockTransfers).get();
    expect(transfers, isEmpty);
  });

  test('another organization cannot touch this variant', () async {
    final result = await repository.applyAdjustment(
      organizationId: otherOrg,
      userId: user,
      deviceId: 'device-1',
      draft: const StockAdjustmentDraft(
        branchId: mainBranch,
        variantId: variant,
        countedQuantity: 99,
        reason: 'Cross-tenant attempt',
      ),
    );

    expect(result, isA<FailureResult<String>>());
    expect(await movementCount(), 0);
  });

  test('inventory stream reports low stock using the variant threshold',
      () async {
    await repository.applyAdjustment(
      organizationId: org,
      userId: user,
      deviceId: 'device-1',
      draft: const StockAdjustmentDraft(
        branchId: mainBranch,
        variantId: variant,
        countedQuantity: 3,
        reason: 'Opening',
      ),
    );

    final items = await repository
        .watchInventory(organizationId: org, branchId: mainBranch)
        .first;

    expect(items, hasLength(1));
    expect(items.single.quantityOnHand, 3);
    expect(items.single.isLowStock, isTrue);

    final lowOnly = await repository
        .watchInventory(
          organizationId: org,
          branchId: mainBranch,
          lowStockOnly: true,
        )
        .first;
    expect(lowOnly, hasLength(1));
  });
}
