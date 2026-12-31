import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zaymax/features/sales/data/held_cart_store.dart';
import 'package:zaymax/features/sales/domain/entities/sales_entities.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('held cart storage round-trips sale and customer details', () async {
    SharedPreferences.setMockInitialValues({});
    const store = HeldCartStore();
    final cart = HeldPosCart(
      id: 'held-1',
      label: 'Customer pickup',
      createdAt: DateTime.utc(2026, 12, 29),
      checkoutKey: 'checkout-1',
      lines: [
        const HeldCartLine(
          variantId: 'variant-1',
          productName: 'Product',
          sku: 'SKU-1',
          unitSymbol: 'pcs',
          quantityOnHand: 8,
          quantity: 2,
          unitPriceMinor: 1250,
        ),
      ],
      customer: const CustomerSummary(
        id: 'customer-1',
        name: 'Customer',
        balanceMinor: 500,
        creditLimitMinor: 5000,
      ),
      discount: const SaleDiscountDraft(
        type: SaleDiscountType.percentage,
        value: 500,
        reason: 'Loyalty',
      ),
      note: 'Pick up later',
    );

    await store.save('org:branch:user', [cart]);
    final restored = await store.load('org:branch:user');

    expect(restored, hasLength(1));
    expect(restored.single.label, cart.label);
    expect(restored.single.checkoutKey, cart.checkoutKey);
    expect(restored.single.totalMinor, 2500);
    expect(restored.single.lines.single.quantityOnHand, 8);
    expect(restored.single.customer?.id, 'customer-1');
    expect(restored.single.discount?.value, 500);
    expect(restored.single.note, 'Pick up later');
    expect(await store.load('other-org:branch:user'), isEmpty);
  });
}
