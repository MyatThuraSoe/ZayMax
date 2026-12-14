import 'package:flutter_test/flutter_test.dart';
import 'package:zaymax/features/orders/domain/entities/order_entities.dart';
import 'package:zaymax/features/orders/domain/services/order_rules.dart';

void main() {
  group('OrderRules.subtotal', () {
    test('sums quantity times price in minor units', () {
      expect(
        OrderRules.subtotal(const [
          OrderLineDraft(variantId: 'a', quantity: 2, unitPriceMinor: 5000),
          OrderLineDraft(variantId: 'b', quantity: 1, unitPriceMinor: 3500),
        ]),
        13500,
      );
    });

    test('rejects empty orders, zero quantity and negative prices', () {
      expect(() => OrderRules.subtotal(const []), throwsArgumentError);
      expect(
        () => OrderRules.subtotal(const [
          OrderLineDraft(variantId: 'a', quantity: 0, unitPriceMinor: 100),
        ]),
        throwsArgumentError,
      );
      expect(
        () => OrderRules.subtotal(const [
          OrderLineDraft(variantId: 'a', quantity: 1, unitPriceMinor: -1),
        ]),
        throwsArgumentError,
      );
    });
  });

  group('OrderRules.total', () {
    test('subtracts discount and adds delivery fee', () {
      expect(
        OrderRules.total(
          subtotalMinor: 10000,
          discountMinor: 1000,
          deliveryFeeMinor: 2500,
        ),
        11500,
      );
    });

    test('rejects discount above subtotal and negative fees', () {
      expect(
        () => OrderRules.total(
          subtotalMinor: 1000,
          discountMinor: 1001,
          deliveryFeeMinor: 0,
        ),
        throwsArgumentError,
      );
      expect(
        () => OrderRules.total(
          subtotalMinor: 1000,
          discountMinor: 0,
          deliveryFeeMinor: -1,
        ),
        throwsArgumentError,
      );
    });
  });

  group('OrderRules.canTransition', () {
    test('follows draft > confirmed > preparing > ready > completed', () {
      expect(
        OrderRules.canTransition(OrderStatus.draft, OrderStatus.confirmed),
        isTrue,
      );
      expect(
        OrderRules.canTransition(OrderStatus.confirmed, OrderStatus.preparing),
        isTrue,
      );
      expect(
        OrderRules.canTransition(OrderStatus.preparing, OrderStatus.ready),
        isTrue,
      );
      expect(
        OrderRules.canTransition(OrderStatus.ready, OrderStatus.completed),
        isTrue,
      );
    });

    test('cannot skip steps', () {
      expect(
        OrderRules.canTransition(OrderStatus.draft, OrderStatus.completed),
        isFalse,
      );
      expect(
        OrderRules.canTransition(OrderStatus.confirmed, OrderStatus.ready),
        isFalse,
      );
    });

    test('any open status can be cancelled', () {
      for (final status in [
        OrderStatus.draft,
        OrderStatus.confirmed,
        OrderStatus.preparing,
        OrderStatus.ready,
      ]) {
        expect(
          OrderRules.canTransition(status, OrderStatus.cancelled),
          isTrue,
          reason: status.code,
        );
      }
    });

    test('completed and cancelled are terminal', () {
      for (final to in OrderStatus.values) {
        expect(OrderRules.canTransition(OrderStatus.completed, to), isFalse);
        expect(OrderRules.canTransition(OrderStatus.cancelled, to), isFalse);
      }
    });
  });
}
