@Tags(['database'])
library;

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zaymax/core/database/app_database.dart';
import 'package:zaymax/core/utils/result.dart';
import 'package:zaymax/features/inventory/data/inventory_repository_impl.dart';
import 'package:zaymax/features/inventory/domain/entities/inventory_entities.dart';
import 'package:zaymax/features/returns/data/sale_return_repository_impl.dart';
import 'package:zaymax/features/returns/domain/entities/sale_return_entities.dart';
import 'package:zaymax/features/sales/data/sales_repository_impl.dart';
import 'package:zaymax/features/sales/domain/entities/sales_entities.dart';

void main() {
  late AppDatabase database;
  late InventoryRepositoryImpl inventory;
  late SalesRepositoryImpl sales;
  late SaleReturnRepositoryImpl returns;

  const organizationId = 'org-1';
  const userId = 'user-1';
  const branchId = 'branch-1';
  const variantId = 'variant-1';

  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    inventory = InventoryRepositoryImpl(database);
    sales = SalesRepositoryImpl(database);
    returns = SaleReturnRepositoryImpl(database);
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
    await database.into(database.branches).insert(
          BranchesCompanion.insert(
            id: branchId,
            organizationId: organizationId,
            name: 'Main',
            isMain: const Value(true),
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
    await inventory.applyAdjustment(
      organizationId: organizationId,
      userId: userId,
      deviceId: 'device-1',
      draft: const StockAdjustmentDraft(
        branchId: branchId,
        variantId: variantId,
        countedQuantity: 10,
        reason: 'Opening',
      ),
    );
  });

  tearDown(() => database.close());

  Future<String> createSale() async {
    final result = await sales.completeCashSale(
      organizationId: organizationId,
      userId: userId,
      deviceId: 'device-1',
      draft: const SaleDraft(
        branchId: branchId,
        lines: [
          SaleLineDraft(
            variantId: variantId,
            quantity: 3,
            unitPriceMinor: 5000,
          ),
        ],
        tenderedMinor: 15000,
        idempotencyKey: 'sale-1',
      ),
    );
    return (result as Success<CompletedSale>).value.id;
  }

  Future<int> onHand() async {
    final row = await database.select(database.inventoryLevels).getSingle();
    return row.quantityOnHand;
  }

  test('restockable return writes refund and restores stock atomically', () async {
    final saleId = await createSale();
    expect(await onHand(), 7);
    final available = await returns.returnableSale(
      organizationId: organizationId,
      saleId: saleId,
    );
    final result = await returns.completeCashReturn(
      organizationId: organizationId,
      userId: userId,
      deviceId: 'device-1',
      draft: SaleReturnDraft(
        saleId: saleId,
        lines: [
          SaleReturnLineDraft(
            saleItemId: available!.lines.single.saleItemId,
            quantity: 2,
            restockable: true,
          ),
        ],
        reason: 'Wrong size',
        idempotencyKey: 'return-1',
      ),
    );
    expect(result, isA<Success<CompletedSaleReturn>>());
    expect((result as Success<CompletedSaleReturn>).value.refundMinor, 10000);
    expect(await onHand(), 9);
    expect(await database.select(database.refunds).get(), hasLength(1));
    final movements = await database.select(database.stockMovements).get();
    expect(
      movements.where(
        (row) => row.movementType == StockMovementType.customerReturn.code,
      ),
      hasLength(1),
    );
  });

  test('non-restockable return refunds but does not restore stock', () async {
    final saleId = await createSale();
    final available = await returns.returnableSale(
      organizationId: organizationId,
      saleId: saleId,
    );
    final result = await returns.completeCashReturn(
      organizationId: organizationId,
      userId: userId,
      deviceId: 'device-1',
      draft: SaleReturnDraft(
        saleId: saleId,
        lines: [
          SaleReturnLineDraft(
            saleItemId: available!.lines.single.saleItemId,
            quantity: 1,
            restockable: false,
          ),
        ],
        reason: 'Damaged',
        idempotencyKey: 'return-damaged',
      ),
    );
    expect(result, isA<Success<CompletedSaleReturn>>());
    expect(await onHand(), 7);
  });

  test('cannot return more than the remaining sold quantity', () async {
    final saleId = await createSale();
    final available = await returns.returnableSale(
      organizationId: organizationId,
      saleId: saleId,
    );
    final result = await returns.completeCashReturn(
      organizationId: organizationId,
      userId: userId,
      deviceId: 'device-1',
      draft: SaleReturnDraft(
        saleId: saleId,
        lines: [
          SaleReturnLineDraft(
            saleItemId: available!.lines.single.saleItemId,
            quantity: 4,
            restockable: true,
          ),
        ],
        reason: 'Invalid quantity',
        idempotencyKey: 'return-too-many',
      ),
    );
    expect(result, isA<FailureResult<CompletedSaleReturn>>());
    expect(await onHand(), 7);
    expect(await database.select(database.refunds).get(), isEmpty);
  });

  test('repeated return operation is idempotent', () async {
    final saleId = await createSale();
    final available = await returns.returnableSale(
      organizationId: organizationId,
      saleId: saleId,
    );
    final draft = SaleReturnDraft(
      saleId: saleId,
      lines: [
        SaleReturnLineDraft(
          saleItemId: available!.lines.single.saleItemId,
          quantity: 1,
          restockable: true,
        ),
      ],
      reason: 'Retry',
      idempotencyKey: 'return-retry',
    );
    final first = await returns.completeCashReturn(
      organizationId: organizationId,
      userId: userId,
      deviceId: 'device-1',
      draft: draft,
    );
    final second = await returns.completeCashReturn(
      organizationId: organizationId,
      userId: userId,
      deviceId: 'device-1',
      draft: draft,
    );
    expect(
      (second as Success<CompletedSaleReturn>).value.id,
      (first as Success<CompletedSaleReturn>).value.id,
    );
    expect(await onHand(), 8);
    expect(await database.select(database.saleReturns).get(), hasLength(1));
  });
}
