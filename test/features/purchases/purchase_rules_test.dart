import 'package:flutter_test/flutter_test.dart';
import 'package:zaymax/features/purchases/domain/entities/purchase_entities.dart';
import 'package:zaymax/features/purchases/domain/services/purchase_rules.dart';

void main() {
  test('line total uses integer minor units', () {
    expect(
      PurchaseRules.lineTotal(unitCostMinor: 1250, quantity: 4),
      5000,
    );
  });

  test('purchase total adds every line', () {
    const lines = [
      PurchaseLineDraft(variantId: 'a', quantity: 2, unitCostMinor: 3000),
      PurchaseLineDraft(variantId: 'b', quantity: 3, unitCostMinor: 1500),
    ];
    expect(PurchaseRules.total(lines), 10500);
  });

  test('zero purchase quantity is rejected', () {
    expect(
      () => PurchaseRules.lineTotal(unitCostMinor: 1000, quantity: 0),
      throwsArgumentError,
    );
  });

  test('payment cannot exceed outstanding balance', () {
    expect(
      () => PurchaseRules.validatePayment(
        totalMinor: 10000,
        alreadyPaidMinor: 7000,
        paymentMinor: 3001,
      ),
      throwsStateError,
    );
  });
}
