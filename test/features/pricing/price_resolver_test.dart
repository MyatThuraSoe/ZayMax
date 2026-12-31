import 'package:flutter_test/flutter_test.dart';
import 'package:zaymax/features/pricing/domain/services/price_resolver.dart';

void main() {
  group('PriceResolver.resolve', () {
    test('prefers a price-list item when present', () {
      expect(
        PriceResolver.resolve(
          baseSellingPriceMinor: 12000,
          listItemPriceMinor: 9500,
        ),
        9500,
      );
    });

    test('falls back to the variant selling price without a list item', () {
      expect(
        PriceResolver.resolve(baseSellingPriceMinor: 12000),
        12000,
      );
      expect(
        PriceResolver.resolve(
          baseSellingPriceMinor: 12000,
          listItemPriceMinor: null,
        ),
        12000,
      );
    });

    test('an explicit zero price-list price is still respected', () {
      expect(
        PriceResolver.resolve(
          baseSellingPriceMinor: 12000,
          listItemPriceMinor: 0,
        ),
        0,
      );
    });
  });
}
