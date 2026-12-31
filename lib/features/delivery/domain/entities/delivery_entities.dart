import 'package:flutter/foundation.dart';

enum DeliveryStatus {
  pending('pending', 'Pending'),
  dispatched('dispatched', 'Dispatched'),
  delivered('delivered', 'Delivered'),
  failed('failed', 'Failed');

  const DeliveryStatus(this.code, this.label);
  final String code;
  final String label;
  static DeliveryStatus fromCode(String code) =>
      values.firstWhere((value) => value.code == code);
}

@immutable
class DeliveryDraft {
  const DeliveryDraft({
    required this.orderId,
    required this.recipientName,
    required this.recipientPhone,
    required this.deliveryAddress,
    this.courierName,
    this.trackingReference,
    this.feeMinor = 0,
    this.scheduledAt,
    this.note,
  });
  final String orderId;
  final String recipientName;
  final String recipientPhone;
  final String deliveryAddress;
  final String? courierName;
  final String? trackingReference;
  final int feeMinor;
  final DateTime? scheduledAt;
  final String? note;
}

@immutable
class DeliverySummary {
  const DeliverySummary({
    required this.id,
    required this.deliveryNumber,
    required this.orderId,
    required this.orderNumber,
    required this.status,
    required this.recipientName,
    required this.recipientPhone,
    required this.deliveryAddress,
    required this.feeMinor,
    required this.createdAt,
    this.courierName,
    this.trackingReference,
    this.scheduledAt,
    this.deliveredAt,
  });
  final String id;
  final String deliveryNumber;
  final String orderId;
  final String orderNumber;
  final String status;
  final String recipientName;
  final String recipientPhone;
  final String deliveryAddress;
  final String? courierName;
  final String? trackingReference;
  final int feeMinor;
  final DateTime createdAt;
  final DateTime? scheduledAt;
  final DateTime? deliveredAt;
}

@immutable
class DeliveryLine {
  const DeliveryLine({
    required this.name,
    required this.sku,
    required this.quantity,
  });
  final String name;
  final String sku;
  final int quantity;
}

@immutable
class DeliveryNote {
  const DeliveryNote({
    required this.summary,
    required this.businessName,
    required this.branchName,
    required this.lines,
    required this.orderTotalMinor,
    required this.balanceDueMinor,
  });
  final DeliverySummary summary;
  final String businessName;
  final String branchName;
  final List<DeliveryLine> lines;
  final int orderTotalMinor;
  final int balanceDueMinor;
}
