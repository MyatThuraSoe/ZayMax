import 'package:flutter_test/flutter_test.dart';
import 'package:zaymax/core/utils/money.dart';

void main() {
  group('Money', () {
    test('adds values in the same currency', () {
      const first = Money(1500);
      const second = Money(2500);

      expect((first + second).minorUnits, 4000);
    });

    test('formats whole Myanmar kyat', () {
      expect(const Money(1250000).format(), '1,250,000 Ks');
      expect(const Money(-500).format(), '-500 Ks');
    });

    test('rejects currency mismatch', () {
      expect(
        () => const Money(1000) + const Money(1000, currencyCode: 'USD'),
        throwsArgumentError,
      );
    });
  });
}
