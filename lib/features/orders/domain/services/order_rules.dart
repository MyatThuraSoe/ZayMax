import '../entities/order_entities.dart';

abstract final class OrderRules {
  static int subtotal(List<OrderLineDraft> lines) {
    if (lines.isEmpty) throw ArgumentError('An order needs at least one item.');
    var total = 0;
    for (final line in lines) {
      if (line.quantity <= 0 || line.unitPriceMinor < 0) {
        throw ArgumentError('Order quantity and price must be valid.');
      }
      total += line.quantity * line.unitPriceMinor;
    }
    return total;
  }

  static int total({
    required int subtotalMinor,
    required int discountMinor,
    required int deliveryFeeMinor,
  }) {
    if (discountMinor < 0 || discountMinor > subtotalMinor) {
      throw ArgumentError('Discount is outside the valid range.');
    }
    if (deliveryFeeMinor < 0) throw ArgumentError('Delivery fee is invalid.');
    return subtotalMinor - discountMinor + deliveryFeeMinor;
  }

  static bool canTransition(OrderStatus from, OrderStatus to) => switch (from) {
        OrderStatus.draft =>
          to == OrderStatus.confirmed || to == OrderStatus.cancelled,
        OrderStatus.confirmed =>
          to == OrderStatus.preparing || to == OrderStatus.cancelled,
        OrderStatus.preparing =>
          to == OrderStatus.ready || to == OrderStatus.cancelled,
        OrderStatus.ready =>
          to == OrderStatus.completed || to == OrderStatus.cancelled,
        OrderStatus.completed || OrderStatus.cancelled => false,
      };
}
