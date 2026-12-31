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
    await database.into(database.organizationSettings).insert(
          OrganizationSettingsCompanion.insert(
            organizationId: organizationId,
            key: 'require_open_shift_for_cash',
            value: 'false',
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

  Future<String> createSale({
    int quantity = 3,
    int unitPriceMinor = 5000,
    SaleDiscountDraft? discount,
    int? tenderedMinor,
    String idempotencyKey = 'sale-1',
  }) async {
    final result = await sales.completeCashSale(
      organizationId: organizationId,
      userId: userId,
      deviceId: 'device-1',
      draft: SaleDraft(
        branchId: branchId,
        lines: [
          SaleLineDraft(
            variantId: variantId,
            quantity: quantity,
            unitPriceMinor: unitPriceMinor,
          ),
        ],
        tenderedMinor: tenderedMinor ?? quantity * unitPriceMinor,
        idempotencyKey: idempotencyKey,
        discount: discount,
      ),
    );
    return (result as Success<CompletedSale>).value.id;
  }

  Future<int> onHand() async {
    final row = await database.select(database.inventoryLevels).getSingle();
    return row.quantityOnHand;
  }

  test('restockable return writes refund and restores stock atomically',
      () async {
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

  test(
      'partial return keeps sale returnable until remaining units are returned',
      () async {
    final saleId = await createSale(quantity: 5);
    final initial = await returns.returnableSale(
      organizationId: organizationId,
      saleId: saleId,
    );
    final firstReturn = await returns.completeCashReturn(
      organizationId: organizationId,
      userId: userId,
      deviceId: 'device-1',
      draft: SaleReturnDraft(
        saleId: saleId,
        lines: [
          SaleReturnLineDraft(
            saleItemId: initial!.lines.single.saleItemId,
            quantity: 3,
            restockable: true,
          ),
        ],
        reason: 'Partial return',
        idempotencyKey: 'return-partial-1',
      ),
    );
    expect(firstReturn, isA<Success<CompletedSaleReturn>>());
    expect(
      (await database.select(database.sales).getSingle()).status,
      'partially_returned',
    );

    final remaining = await returns.returnableSale(
      organizationId: organizationId,
      saleId: saleId,
    );
    expect(remaining!.lines.single.returnedQuantity, 3);
    final secondReturn = await returns.completeCashReturn(
      organizationId: organizationId,
      userId: userId,
      deviceId: 'device-1',
      draft: SaleReturnDraft(
        saleId: saleId,
        lines: [
          SaleReturnLineDraft(
            saleItemId: remaining.lines.single.saleItemId,
            quantity: 2,
            restockable: true,
          ),
        ],
        reason: 'Remaining items',
        idempotencyKey: 'return-partial-2',
      ),
    );
    expect(secondReturn, isA<Success<CompletedSaleReturn>>());
    expect(
      (await database.select(database.sales).getSingle()).status,
      'returned',
    );
  });

  test('discount is allocated to line and split refunds reconcile exactly',
      () async {
    final saleId = await createSale(
      quantity: 2,
      discount: const SaleDiscountDraft(
        type: SaleDiscountType.fixed,
        value: 500,
      ),
      idempotencyKey: 'sale-discounted',
    );
    var item = await database.select(database.saleItems).getSingle();
    expect(item.lineDiscountMinor, 500);
    await (database.update(database.saleItems)
          ..where((row) => row.id.equals(item.id)))
        .write(const SaleItemsCompanion(lineDiscountMinor: Value(0)));
    await database.applySaleItemDiscountBackfill();
    item = await database.select(database.saleItems).getSingle();
    expect(item.lineDiscountMinor, 500);

    final refunds = <int>[];
    for (var index = 0; index < 2; index++) {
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
              restockable: true,
            ),
          ],
          reason: 'Discounted item return',
          idempotencyKey: 'return-discounted-$index',
        ),
      );
      expect(result, isA<Success<CompletedSaleReturn>>());
      refunds.add((result as Success<CompletedSaleReturn>).value.refundMinor);
    }
    expect(refunds, [4750, 4750]);
    expect(refunds.reduce((sum, value) => sum + value), 9500);
  });

  test('partial refunds include allocated sale tax and reconcile', () async {
    await (database.update(database.organizations)
          ..where((row) => row.id.equals(organizationId)))
        .write(
      const OrganizationsCompanion(
        taxPercentageBasisPoints: Value(1000),
      ),
    );
    final saleId = await createSale(
      quantity: 3,
      tenderedMinor: 16500,
      idempotencyKey: 'sale-taxed-return',
    );
    final refunds = <int>[];
    for (var index = 0; index < 2; index++) {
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
              quantity: index == 0 ? 2 : 1,
              restockable: true,
            ),
          ],
          reason: 'Taxed sale return',
          idempotencyKey: 'return-taxed-$index',
        ),
      );
      expect(result, isA<Success<CompletedSaleReturn>>());
      refunds.add((result as Success<CompletedSaleReturn>).value.refundMinor);
    }
    expect(refunds, [11000, 5500]);
    expect(refunds.reduce((sum, amount) => sum + amount), 16500);
    final storedReturns = await (database.select(database.saleReturns)
          ..where((row) => row.saleId.equals(saleId)))
        .get();
    expect(
      storedReturns.map((row) => row.taxRefundMinor),
      [1000, 500],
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
