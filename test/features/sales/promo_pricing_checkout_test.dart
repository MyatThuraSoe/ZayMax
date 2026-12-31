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
import 'package:zaymax/features/sales/data/sales_repository_impl.dart';
import 'package:zaymax/features/sales/domain/entities/sales_entities.dart';

/// Requires a native sqlite3 library. Run with `flutter test --tags database`.
void main() {
  late AppDatabase database;
  late SalesRepositoryImpl sales;
  late InventoryRepositoryImpl inventory;

  const org = 'org-1';
  const user = 'user-1';
  const branch = 'branch-main';
  const device = 'device-1';
  const variantA = 'variant-a';
  const variantB = 'variant-b';

  Future<void> stock(String variantId, int quantity) async {
    await inventory.applyAdjustment(
      organizationId: org,
      userId: user,
      deviceId: device,
      draft: StockAdjustmentDraft(
        branchId: branch,
        variantId: variantId,
        countedQuantity: quantity,
        reason: 'Opening',
      ),
    );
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
    await database.into(database.organizations).insert(
          OrganizationsCompanion.insert(
            id: org,
            name: 'Shop',
            ownerUserId: user,
          ),
        );
    await database.into(database.memberships).insert(
          MembershipsCompanion.insert(
            id: 'membership-1',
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

    final now = DateTime.now();
    await database.into(database.priceLists).insert(
          PriceListsCompanion.insert(
            id: 'list-1',
            organizationId: org,
            name: 'Retail list',
            isActive: const Value(true),
          ),
        );
    await database.into(database.priceListItems).insert(
          PriceListItemsCompanion.insert(
            id: 'list-item-a',
            organizationId: org,
            priceListId: 'list-1',
            variantId: variantA,
            priceMinor: 4000,
          ),
        );
    await database.into(database.promotions).insert(
          PromotionsCompanion.insert(
            id: 'promo-percent',
            organizationId: org,
            name: 'Bulk promo',
            type: 'percentage_off',
            scope: 'product',
            scopeId: const Value('product-1'),
            startsAt: now.subtract(const Duration(days: 1)),
            endsAt: now.add(const Duration(days: 1)),
          ),
        );
    await database.into(database.promotionTiers).insert(
          PromotionTiersCompanion.insert(
            id: 'tier-1',
            promotionId: 'promo-percent',
            minQty: 1,
            value: 1000,
          ),
        );
    await database.into(database.promotionTiers).insert(
          PromotionTiersCompanion.insert(
            id: 'tier-5',
            promotionId: 'promo-percent',
            minQty: 5,
            value: 2000,
          ),
        );
    await database.into(database.promotions).insert(
          PromotionsCompanion.insert(
            id: 'promo-fixed',
            organizationId: org,
            name: 'Fixed promo',
            type: 'fixed_off_per_unit',
            scope: 'all',
            startsAt: now.subtract(const Duration(days: 1)),
            endsAt: now.add(const Duration(days: 1)),
          ),
        );
    await database.into(database.promotionTiers).insert(
          PromotionTiersCompanion.insert(
            id: 'tier-fixed',
            promotionId: 'promo-fixed',
            minQty: 1,
            value: 600,
          ),
        );
  });

  tearDown(() => database.close());

  test('price list, best promotion and manual discount combine at checkout',
      () async {
    await stock(variantA, 20);
    await stock(variantB, 20);

    final result = await sales.completeCashSale(
      organizationId: org,
      userId: user,
      deviceId: device,
      draft: const SaleDraft(
        branchId: branch,
        lines: [
          SaleLineDraft(
            variantId: variantA,
            quantity: 6,
            unitPriceMinor: 4000,
          ),
          SaleLineDraft(
            variantId: variantB,
            quantity: 2,
            unitPriceMinor: 3500,
          ),
        ],
        tenderedMinor: 21900,
        idempotencyKey: 'promo-checkout-1',
        priceListId: 'list-1',
        discount: SaleDiscountDraft(
          type: SaleDiscountType.percentage,
          value: 1000,
          reason: 'Loyalty',
        ),
      ),
    );

    expect(result, isA<Success<CompletedSale>>());
    final sale = (result as Success<CompletedSale>).value;
    // Gross = 6 * 4000 + 2 * 3500 = 31000.
    // Promo A = 20% of 24000 = 4800 (beats fixed 3600).
    // Promo B = fixed 600/unit * 2 = 1200.
    // Discount = 10% of 31000 = 3100.
    // Taxable total = 31000 - 3100 - 4800 - 1200 = 21900.
    expect(sale.subtotalMinor, 31000);
    expect(sale.discountMinor, 3100);
    expect(sale.totalMinor, 21900);
    expect(sale.changeMinor, 0);

    final saleRow = await (database.select(database.sales)
          ..where((row) => row.id.equals(sale.id)))
        .getSingle();
    expect(saleRow.priceListId, 'list-1');

    final items = await (database.select(database.saleItems)
          ..where((row) => row.saleId.equals(sale.id)))
        .get();
    final itemA = items.firstWhere((row) => row.productVariantId == variantA);
    final itemB = items.firstWhere((row) => row.productVariantId == variantB);
    expect(itemA.unitPriceMinor, 4000);
    expect(itemA.lineTotalMinor, 24000);
    expect(itemA.promotionId, 'promo-percent');
    expect(itemA.promotionSavingMinor, 4800);
    expect(itemB.unitPriceMinor, 3500);
    expect(itemB.lineTotalMinor, 7000);
    expect(itemB.promotionId, isNotNull);
    // The fixed promo (600/unit on quantity 2) is the best for variant B.
    expect(itemB.promotionSavingMinor, 1200);
    // Manual discount is allocated proportionally across lines.
    expect(
      itemA.lineDiscountMinor + itemB.lineDiscountMinor,
      3100,
    );

    final receipt = await sales.saleReceipt(
      organizationId: org,
      saleId: sale.id,
    );
    expect(receipt, isNotNull);
    final receiptLineA = receipt!.lines.firstWhere(
      (line) => line.variantName == null && line.sku == 'BAS-0001',
    );
    expect(receiptLineA.promotionName, 'Bulk promo');
    expect(receiptLineA.promotionSavingMinor, 4800);
    expect(receiptLineA.unitPriceMinor, 4000);
    expect(receipt.promotionSavingsMinor, 4800 + 1200);
    expect(receipt.lines, hasLength(2));
  });

  test('a stale cart price is rejected when a price list applies', () async {
    await stock(variantA, 20);

    final result = await sales.completeCashSale(
      organizationId: org,
      userId: user,
      deviceId: device,
      draft: const SaleDraft(
        branchId: branch,
        lines: [
          SaleLineDraft(
            variantId: variantA,
            quantity: 1,
            unitPriceMinor: 5000,
          ),
        ],
        tenderedMinor: 5000,
        idempotencyKey: 'promo-stale-price',
        priceListId: 'list-1',
      ),
    );
    expect(result, isA<FailureResult<CompletedSale>>());
    expect(await database.select(database.sales).get(), isEmpty);
  });

  test('manual discount cap is checked on gross subtotal before promo savings',
      () async {
    await stock(variantA, 20);
    await (database.update(database.memberships)
          ..where((row) => row.id.equals('membership-1')))
        .write(const MembershipsCompanion(isOwner: Value(false)));
    await database.into(database.memberBranches).insert(
          MemberBranchesCompanion.insert(
            membershipId: 'membership-1',
            branchId: branch,
          ),
        );

    // 12% manual discount on gross 24000 = 2880 > 10% cashier cap, even
    // though the promo saving would bring the net discount share lower.
    final rejected = await sales.completeCashSale(
      organizationId: org,
      userId: user,
      deviceId: device,
      draft: const SaleDraft(
        branchId: branch,
        lines: [
          SaleLineDraft(
            variantId: variantA,
            quantity: 6,
            unitPriceMinor: 4000,
          ),
        ],
        tenderedMinor: 16800,
        idempotencyKey: 'promo-cap-rejected',
        priceListId: 'list-1',
        discount: SaleDiscountDraft(
          type: SaleDiscountType.percentage,
          value: 1200,
          reason: 'Over cap',
        ),
      ),
    );
    expect(rejected, isA<FailureResult<CompletedSale>>());
    expect(
      (rejected as FailureResult<CompletedSale>).failure,
      isA<ValidationFailure>(),
    );
    expect(await database.select(database.sales).get(), isEmpty);

    // Exactly 10% is allowed: 24000 - 2400 - 4800 = 16800.
    final allowed = await sales.completeCashSale(
      organizationId: org,
      userId: user,
      deviceId: device,
      draft: const SaleDraft(
        branchId: branch,
        lines: [
          SaleLineDraft(
            variantId: variantA,
            quantity: 6,
            unitPriceMinor: 4000,
          ),
        ],
        tenderedMinor: 16800,
        idempotencyKey: 'promo-cap-allowed',
        priceListId: 'list-1',
        discount: SaleDiscountDraft(
          type: SaleDiscountType.percentage,
          value: 1000,
          reason: 'Within cap',
        ),
      ),
    );
    expect(allowed, isA<Success<CompletedSale>>());
    expect((allowed as Success<CompletedSale>).value.totalMinor, 16800);
  });
}
