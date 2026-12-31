import 'package:flutter_test/flutter_test.dart';
import 'package:zaymax/features/inventory/domain/entities/inventory_entities.dart';
import 'package:zaymax/features/inventory/domain/services/stock_rules.dart';

void main() {
  group('StockRules.adjustmentDelta', () {
    test('returns positive delta when counted stock is higher', () {
      expect(
        StockRules.adjustmentDelta(currentQuantity: 10, countedQuantity: 14),
        4,
      );
    });

    test('returns negative delta when counted stock is lower', () {
      expect(
        StockRules.adjustmentDelta(currentQuantity: 10, countedQuantity: 3),
        -7,
      );
    });

    test('rejects negative physical counts', () {
      expect(
        () =>
            StockRules.adjustmentDelta(currentQuantity: 5, countedQuantity: -1),
        throwsArgumentError,
      );
    });
  });

  group('StockRules.quantityAfter', () {
    test('applies signed deltas', () {
      expect(StockRules.quantityAfter(currentQuantity: 5, quantityDelta: 3), 8);
      expect(
        StockRules.quantityAfter(currentQuantity: 5, quantityDelta: -5),
        0,
      );
    });

    test('refuses to drive stock below zero by default', () {
      expect(
        () => StockRules.quantityAfter(currentQuantity: 2, quantityDelta: -3),
        throwsStateError,
      );
    });

    test('rejects zero-quantity movements', () {
      expect(
        () => StockRules.quantityAfter(currentQuantity: 2, quantityDelta: 0),
        throwsArgumentError,
      );
    });
  });

  group('StockMovementType', () {
    test('round-trips through its persisted code', () {
      for (final type in StockMovementType.values) {
        expect(StockMovementType.fromCode(type.code), type);
      }
    });

    test('classifies direction of stock change', () {
      expect(StockMovementType.purchaseReceived.increasesStock, isTrue);
      expect(StockMovementType.customerReturn.increasesStock, isTrue);
      expect(StockMovementType.saleIssued.increasesStock, isFalse);
      expect(StockMovementType.transferOut.increasesStock, isFalse);
      expect(StockMovementType.damaged.increasesStock, isFalse);
    });
  });

  group('InventorySummary', () {
    const items = [
      InventoryItem(
        variantId: 'a',
        productId: 'p1',
        productName: 'Basic T-Shirt',
        variantName: 'Black / M',
        sku: 'BAS-0001',
        unitSymbol: 'pcs',
        quantityOnHand: 12,
        lowStockThreshold: 5,
        costPriceMinor: 3000,
        sellingPriceMinor: 5000,
      ),
      InventoryItem(
        variantId: 'b',
        productId: 'p1',
        productName: 'Basic T-Shirt',
        variantName: 'White / L',
        sku: 'BAS-0002',
        unitSymbol: 'pcs',
        quantityOnHand: 4,
        lowStockThreshold: 5,
        costPriceMinor: 3000,
        sellingPriceMinor: 5000,
      ),
      InventoryItem(
        variantId: 'c',
        productId: 'p2',
        productName: 'Water 1L',
        sku: 'WAT-0003',
        unitSymbol: 'pcs',
        quantityOnHand: 0,
        lowStockThreshold: 10,
        costPriceMinor: 300,
        sellingPriceMinor: 500,
      ),
    ];

    test('aggregates counts and stock value at cost with integers', () {
      final summary = InventorySummary.fromItems(items);
      expect(summary.variantCount, 3);
      expect(summary.totalQuantity, 16);
      expect(summary.lowStockCount, 2);
      expect(summary.outOfStockCount, 1);
      expect(summary.stockValueMinor, 12 * 3000 + 4 * 3000);
    });

    test('builds readable display names', () {
      expect(items[0].displayName, 'Basic T-Shirt · Black / M');
      expect(items[2].displayName, 'Water 1L');
    });
  });
}
