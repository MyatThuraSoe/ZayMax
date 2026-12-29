import '../entities/sales_entities.dart';

abstract final class SaleRules {
  static int lineTotal({
    required int unitPriceMinor,
    required int quantity,
  }) {
    if (unitPriceMinor < 0) {
      throw ArgumentError.value(
        unitPriceMinor,
        'unitPriceMinor',
        'Unit price cannot be negative.',
      );
    }
    if (quantity <= 0) {
      throw ArgumentError.value(
        quantity,
        'quantity',
        'Sale quantity must be greater than zero.',
      );
    }
    return unitPriceMinor * quantity;
  }

  static int subtotal(Iterable<SaleLineDraft> lines) => lines.fold(
        0,
        (total, line) =>
            total +
            lineTotal(
              unitPriceMinor: line.unitPriceMinor,
              quantity: line.quantity,
            ),
      );

  static int discountAmount({
    required int subtotalMinor,
    SaleDiscountDraft? discount,
  }) {
    if (subtotalMinor < 0) {
      throw ArgumentError.value(subtotalMinor, 'subtotalMinor');
    }
    if (discount == null) return 0;
    if (discount.value <= 0) {
      throw ArgumentError.value(
        discount.value,
        'discount.value',
        'Discount must be greater than zero.',
      );
    }
    final amount = switch (discount.type) {
      SaleDiscountType.fixed => discount.value,
      SaleDiscountType.percentage => _percentageAmount(
          subtotalMinor,
          discount.value,
        ),
    };
    if (amount > subtotalMinor) {
      throw ArgumentError('Discount cannot exceed the subtotal.');
    }
    return amount;
  }

  static int total({
    required int subtotalMinor,
    required int discountMinor,
  }) {
    if (discountMinor < 0 || discountMinor > subtotalMinor) {
      throw ArgumentError('Invalid sale discount.');
    }
    return subtotalMinor - discountMinor;
  }

  static int taxAmount({
    required int taxableMinor,
    required int taxBasisPoints,
  }) {
    if (taxableMinor < 0 || taxBasisPoints < 0 || taxBasisPoints > 10000) {
      throw ArgumentError('Invalid taxable amount or tax percentage.');
    }
    return (taxableMinor * taxBasisPoints + 5000) ~/ 10000;
  }

  static List<int> allocateDiscountToLines({
    required List<int> lineTotalsMinor,
    required int discountMinor,
  }) =>
      allocateAmountToLines(
        lineTotalsMinor: lineTotalsMinor,
        amountMinor: discountMinor,
      );

  static List<int> allocateAmountToLines({
    required List<int> lineTotalsMinor,
    required int amountMinor,
  }) {
    if (lineTotalsMinor.any((amount) => amount < 0)) {
      throw ArgumentError('Line totals cannot be negative.');
    }
    final subtotal = lineTotalsMinor.fold<int>(0, (sum, value) => sum + value);
    if (amountMinor < 0 || amountMinor > subtotal) {
      throw ArgumentError('Invalid proportional amount allocation.');
    }
    if (subtotal == 0) return List.filled(lineTotalsMinor.length, 0);

    final allocations = [
      for (final amount in lineTotalsMinor) amountMinor * amount ~/ subtotal,
    ];
    var remainder =
        amountMinor - allocations.fold<int>(0, (sum, amount) => sum + amount);
    final order = List.generate(lineTotalsMinor.length, (index) => index)
      ..sort((left, right) {
        final leftRemainder = amountMinor * lineTotalsMinor[left] % subtotal;
        final rightRemainder = amountMinor * lineTotalsMinor[right] % subtotal;
        final byRemainder = rightRemainder.compareTo(leftRemainder);
        return byRemainder != 0 ? byRemainder : left.compareTo(right);
      });
    for (final index in order) {
      if (remainder == 0) break;
      allocations[index]++;
      remainder--;
    }
    return allocations;
  }

  static int amountForQuantity({
    required int totalMinor,
    required int totalQuantity,
    required int quantity,
  }) {
    if (totalMinor < 0 ||
        totalQuantity <= 0 ||
        quantity < 0 ||
        quantity > totalQuantity) {
      throw ArgumentError('Invalid proportional amount.');
    }
    return (totalMinor * quantity + totalQuantity ~/ 2) ~/ totalQuantity;
  }

  static int changeDue({
    required int totalMinor,
    required int tenderedMinor,
  }) {
    if (tenderedMinor < totalMinor) {
      throw ArgumentError('Tendered cash is below the sale total.');
    }
    return tenderedMinor - totalMinor;
  }

  static int _percentageAmount(int subtotalMinor, int basisPoints) {
    if (basisPoints <= 0 || basisPoints > 10000) {
      throw ArgumentError.value(
        basisPoints,
        'basisPoints',
        'Percentage discount must be above 0% and at most 100%.',
      );
    }
    // Half-up rounding without using floating point arithmetic.
    return (subtotalMinor * basisPoints + 5000) ~/ 10000;
  }
}
