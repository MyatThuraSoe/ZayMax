/// Pure inventory rules shared by transactional repository operations and tests.
abstract final class StockRules {
  static int adjustmentDelta({
    required int currentQuantity,
    required int countedQuantity,
  }) {
    if (countedQuantity < 0) {
      throw ArgumentError.value(
        countedQuantity,
        'countedQuantity',
        'Counted stock cannot be negative.',
      );
    }
    return countedQuantity - currentQuantity;
  }

  static int quantityAfter({
    required int currentQuantity,
    required int quantityDelta,
    bool allowNegative = false,
  }) {
    if (quantityDelta == 0) {
      throw ArgumentError.value(
        quantityDelta,
        'quantityDelta',
        'A stock movement cannot have zero quantity.',
      );
    }
    final next = currentQuantity + quantityDelta;
    if (!allowNegative && next < 0) {
      throw StateError('Insufficient stock for this operation.');
    }
    return next;
  }

  static void validateTransferQuantity(int quantity) {
    if (quantity <= 0) {
      throw ArgumentError.value(
        quantity,
        'quantity',
        'Transfer quantity must be greater than zero.',
      );
    }
  }
}
