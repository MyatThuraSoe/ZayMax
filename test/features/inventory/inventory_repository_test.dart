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
            name: 'Product',
            unitId: 'unit-1',
          ),
        );
    await database.into(database.productVariants).insert(
          ProductVariantsCompanion.insert(
            id: variant,
            organizationId: org,
            productId: 'product-1',
            sku: 'SKU-1',
            costPriceMinor: 1000,
            sellingPriceMinor: 1500,
          ),
        );
  });

  tearDown(() => database.close());

  test('opening adjustment creates level and one movement', () async {
    final result = await repository.applyAdjustment(
      organizationId: org,
      userId: user,
      deviceId: 'device-1',
      draft: StockAdjustmentDraft(
        branchId: mainBranch,
        variantId: variant,
        countedQuantity: 10,
        reason: 'Opening count',
      ),
    );
    expect(result, isA<Success<String>>());

    final level = await database.select(database.inventoryLevels).getSingle();
    expect(level.quantityOnHand, 10);
    final movement = await database.select(database.stockMovements).getSingle();
    expect(movement.quantityDelta, 10);
    expect(movement.quantityAfter, 10);
    expect(movement.movementType, StockMovementType.adjustmentIncrease.code);
  });

  test('no-op adjustment is rejected and writes nothing', () async {
    await repository.applyAdjustment(
      organizationId: org,
      userId: user,
      deviceId: 'device-1',
      draft: StockAdjustmentDraft(
        branchId: mainBranch,
        variantId: variant,
        countedQuantity: 4,
        reason: 'Opening',
      ),
    );
    final result = await repository.applyAdjustment(
      organizationId: org,
      userId: user,
      deviceId: 'device-1',
      draft: StockAdjustmentDraft(
        branchId: mainBranch,
        variantId: variant,
        countedQuantity: 4,
        reason: 'No change',
      ),
    );
    expect(result, isA<FailureResult<String>>());
    expect(await database.select(database.stockAdjustments).get(), hasLength(1));
  });

  test('transfer is atomic and writes both movement legs', () async {
    await repository.applyAdjustment(
      organizationId: org,
      userId: user,
      deviceId: 'device-1',
      draft: StockAdjustmentDraft(
        branchId: mainBranch,
        variantId: variant,
        countedQuantity: 8,
        reason: 'Opening',
      ),
    );
    final result = await repository.transferStock(
      organizationId: org,
      userId: user,
      deviceId: 'device-1',
      draft: StockTransferDraft(
        sourceBranchId: mainBranch,
        destinationBranchId: secondBranch,
        variantId: variant,
        quantity: 3,
        reason: 'Rebalance',
      ),
    );
    expect(result, isA<Success<String>>());
    final levels = await database.select(database.inventoryLevels).get();
    expect(levels.map((e) => e.quantityOnHand), containsAll([5, 3]));
    final movements = await database.select(database.stockMovements).get();
    expect(movements, hasLength(3));
    expect(movements[1].movementType, StockMovementType.transferOut.code);
    expect(movements[2].movementType, StockMovementType.transferIn.code);
  });

  test('insufficient transfer rolls back both branches', () async {
    await repository.applyAdjustment(
      organizationId: org,
      userId: user,
      deviceId: 'device-1',
      draft: StockAdjustmentDraft(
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
      draft: StockTransferDraft(
        sourceBranchId: mainBranch,
        destinationBranchId: secondBranch,
        variantId: variant,
        quantity: 3,
        reason: 'Too much',
      ),
    );
    expect(result, isA<FailureResult<String>>());
    final levels = await database.select(database.inventoryLevels).get();
    expect(levels, hasLength(1));
    expect(levels.single.quantityOnHand, 2);
  });

  test('rejects a branch from another organization', () async {
    final result = await repository.applyAdjustment(
      organizationId: org,
      userId: user,
      deviceId: 'device-1',
      draft: StockAdjustmentDraft(
        branchId: 'other-branch',
        variantId: variant,
        countedQuantity: 1,
        reason: 'Wrong tenant',
      ),
    );
    expect(result, isA<FailureResult<String>>());
    expect(await database.select(database.inventoryLevels).get(), isEmpty);
  });
}
