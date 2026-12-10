import 'package:flutter_test/flutter_test.dart';
import 'package:zaymax/features/sales/domain/entities/sales_entities.dart';
import 'package:zaymax/features/sales/domain/services/sale_rules.dart';

void main() {
  group('line totals', () {
    test('multiplies integer minor units', () {
      expect(
        SaleRules.lineTotal(unitPriceMinor: 2500, quantity: 3),
        7500,
      );
    });

    test('rejects a zero or negative quantity', () {
      expect(
        () => SaleRules.lineTotal(unitPriceMinor: 1000, quantity: 0),
        throwsArgumentError,
      );
      expect(
        () => SaleRules.lineTotal(unitPriceMinor: 1000, quantity: -2),
        throwsArgumentError,
      );
    });

    test('sums a multi-line cart', () {
      const lines = [
        SaleLineDraft(variantId: 'a', quantity: 2, unitPriceMinor: 1500),
        SaleLineDraft(variantId: 'b', quantity: 1, unitPriceMinor: 4000),
      ];
      expect(SaleRules.subtotal(lines), 7000);
    });
  });

  group('discounts', () {
    test('no discount returns zero', () {
      expect(SaleRules.discountAmount(subtotalMinor: 10000), 0);
    });

    test('fixed discount is taken as minor units', () {
      expect(
        SaleRules.discountAmount(
          subtotalMinor: 10000,
          discount: const SaleDiscountDraft(
            type: SaleDiscountType.fixed,
            value: 1500,
          ),
        ),
        1500,
      );
    });

    test('percentage discount uses basis points', () {
      expect(
        SaleRules.discountAmount(
          subtotalMinor: 10000,
          discount: const SaleDiscountDraft(
            type: SaleDiscountType.percentage,
            value: 1000,
          ),
        ),
        1000,
      );
    });

    test('percentage discount rounds half up without floating point', () {
      // 7.5% of 333 = 24.975 -> 25
      expect(
        SaleRules.discountAmount(
          subtotalMinor: 333,
          discount: const SaleDiscountDraft(
            type: SaleDiscountType.percentage,
            value: 750,
          ),
        ),
        25,
      );
    });

    test('a discount above the subtotal is rejected', () {
      expect(
        () => SaleRules.discountAmount(
          subtotalMinor: 1000,
          discount: const SaleDiscountDraft(
            type: SaleDiscountType.fixed,
            value: 1001,
          ),
        ),
        throwsArgumentError,
      );
    });

    test('a percentage above 100 is rejected', () {
      expect(
        () => SaleRules.discountAmount(
          subtotalMinor: 1000,
          discount: const SaleDiscountDraft(
            type: SaleDiscountType.percentage,
            value: 10001,
          ),
        ),
        throwsArgumentError,
      );
    });
  });

  group('totals and change', () {
    test('total subtracts the discount', () {
      expect(
        SaleRules.total(subtotalMinor: 10000, discountMinor: 2500),
        7500,
      );
    });

    test('change is tendered minus total', () {
      expect(
        SaleRules.changeDue(totalMinor: 7500, tenderedMinor: 10000),
        2500,
      );
    });

    test('exact cash gives zero change', () {
      expect(
        SaleRules.changeDue(totalMinor: 7500, tenderedMinor: 7500),
        0,
      );
    });

    test('underpayment is rejected', () {
      expect(
        () => SaleRules.changeDue(totalMinor: 7500, tenderedMinor: 7000),
        throwsArgumentError,
      );
    });
  });
}
