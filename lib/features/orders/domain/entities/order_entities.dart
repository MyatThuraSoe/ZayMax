import 'package:flutter/foundation.dart';

enum OrderSource {
  facebook('facebook', 'Facebook'),
  messenger('messenger', 'Messenger'),
  phone('phone', 'Phone'),
  walkIn('walk_in', 'Walk-in'),
  other('other', 'Other');

  const OrderSource(this.code, this.label);
  final String code;
  final String label;
}

enum OrderStatus {
  draft('draft', 'Draft'),
  confirmed('confirmed', 'Confirmed'),
  preparing('preparing', 'Preparing'),
  ready('ready', 'Ready'),
  completed('completed', 'Completed'),
  cancelled('cancelled', 'Cancelled');

  const OrderStatus(this.code, this.label);
  final String code;
  final String label;
  static OrderStatus fromCode(String code) =>
      values.firstWhere((value) => value.code == code);
}

@immutable
class OrderProduct {
  const OrderProduct({
    required this.variantId,
    required this.name,
    required this.sku,
    required this.priceMinor,
    required this.quantityOnHand,
  });
  final String variantId;
  final String name;
  final String sku;
  final int priceMinor;
  final int quantityOnHand;
}

@immutable
class OrderLineDraft {
  const OrderLineDraft({
    required this.variantId,
    required this.quantity,
    required this.unitPriceMinor,
  });
  final String variantId;
  final int quantity;
  final int unitPriceMinor;
}

@immutable
class OrderDraft {
  const OrderDraft({
    required this.branchId,
    required this.source,
    required this.lines,
    required this.idempotencyKey,
    this.customerId,
    this.discountMinor = 0,
    this.deliveryFeeMinor = 0,
    this.recipientName,
    this.recipientPhone,
    this.deliveryAddress,
    this.note,
  });
  final String branchId;
  final OrderSource source;
  final String? customerId;
  final List<OrderLineDraft> lines;
  final int discountMinor;
  final int deliveryFeeMinor;
  final String? recipientName;
  final String? recipientPhone;
  final String? deliveryAddress;
  final String? note;
  final String idempotencyKey;
}

@immutable
class OrderSummary {
  const OrderSummary({
    required this.id,
    required this.orderNumber,
    required this.status,
    required this.paymentStatus,
    required this.source,
    required this.totalMinor,
    required this.amountPaidMinor,
    required this.orderedAt,
    this.customerName,
  });
  final String id;
  final String orderNumber;
  final String status;
  final String paymentStatus;
  final String source;
  final String? customerName;
  final int totalMinor;
  final int amountPaidMinor;
  final DateTime orderedAt;
  int get balanceMinor => totalMinor - amountPaidMinor;
}

@immutable
class OrderLineDetail {
  const OrderLineDetail({
    required this.id,
    required this.variantId,
    required this.name,
    required this.sku,
    required this.quantity,
    required this.unitPriceMinor,
    required this.lineTotalMinor,
  });
  final String id;
  final String variantId;
  final String name;
  final String sku;
  final int quantity;
  final int unitPriceMinor;
  final int lineTotalMinor;
}

@immutable
class OrderDetail {
  const OrderDetail({
    required this.summary,
    required this.branchId,
    required this.lines,
    this.customerId,
    this.recipientName,
    this.recipientPhone,
    this.deliveryAddress,
    this.note,
  });
  final OrderSummary summary;
  final String branchId;
  final String? customerId;
  final List<OrderLineDetail> lines;
  final String? recipientName;
  final String? recipientPhone;
  final String? deliveryAddress;
  final String? note;
}
