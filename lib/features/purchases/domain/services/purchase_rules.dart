import '../entities/purchase_entities.dart';

abstract final class PurchaseRules {
  static int lineTotal({
    required int unitCostMinor,
    required int quantity,
  }) {
    if (unitCostMinor < 0) {
      throw ArgumentError.value(
        unitCostMinor,
        'unitCostMinor',
        'Unit cost cannot be negative.',
      );
    }
    if (quantity <= 0) {
      throw ArgumentError.value(
        quantity,
        'quantity',
        'Purchase quantity must be greater than zero.',
      );
    }
    return unitCostMinor * quantity;
  }

  static int total(Iterable<PurchaseLineDraft> lines) => lines.fold(
        0,
        (sum, line) =>
            sum +
            lineTotal(
              unitCostMinor: line.unitCostMinor,
              quantity: line.quantity,
            ),
      );

  static void validatePayment({
    required int totalMinor,
    required int alreadyPaidMinor,
    required int paymentMinor,
  }) {
    if (paymentMinor <= 0) {
      throw ArgumentError.value(
        paymentMinor,
        'paymentMinor',
        'Payment must be greater than zero.',
      );
    }
    if (alreadyPaidMinor + paymentMinor > totalMinor) {
      throw StateError('Payment exceeds the outstanding purchase balance.');
    }
  }
}
