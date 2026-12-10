import 'package:flutter_test/flutter_test.dart';
import 'package:zaymax/features/delivery/domain/entities/delivery_entities.dart';
import 'package:zaymax/features/delivery/domain/services/delivery_rules.dart';

void main() {
  test('pending only moves to dispatched', () {
    expect(
      DeliveryRules.nextStatuses(DeliveryStatus.pending),
      [DeliveryStatus.dispatched],
    );
  });

  test('dispatched can succeed or fail', () {
    expect(
      DeliveryRules.nextStatuses(DeliveryStatus.dispatched),
      containsAll([DeliveryStatus.delivered, DeliveryStatus.failed]),
    );
  });

  test('failed can be retried', () {
    expect(
      DeliveryRules.canTransition(
        DeliveryStatus.failed,
        DeliveryStatus.dispatched,
      ),
      isTrue,
    );
  });

  test('delivered is terminal', () {
    expect(DeliveryRules.nextStatuses(DeliveryStatus.delivered), isEmpty);
  });

  test('a delivery cannot skip dispatch', () {
    expect(
      DeliveryRules.canTransition(
        DeliveryStatus.pending,
        DeliveryStatus.delivered,
      ),
      isFalse,
    );
  });
}
