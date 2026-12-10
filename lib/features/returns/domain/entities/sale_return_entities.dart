import 'package:flutter/foundation.dart';

@immutable
class ReturnableSaleLine {
  const ReturnableSaleLine({
    required this.saleItemId,
    required this.variantId,
    required this.displayName,
    required this.sku,
    required this.soldQuantity,
    required this.returnedQuantity,
    required this.unitPriceMinor,
  });

  final String saleItemId;
  final String variantId;
  final String displayName;
  final String sku;
  final int soldQuantity;
  final int returnedQuantity;
  final int unitPriceMinor;

  int get availableQuantity => soldQuantity - returnedQuantity;
}

@immutable
class ReturnableSale {
  const ReturnableSale({
    required this.saleId,
    required this.receiptNumber,
    required this.branchId,
    required this.totalMinor,
    required this.completedAt,
    required this.lines,
  });

  final String saleId;
  final String receiptNumber;
  final String branchId;
  final int totalMinor;
  final DateTime completedAt;
  final List<ReturnableSaleLine> lines;
}

@immutable
class SaleReturnLineDraft {
  const SaleReturnLineDraft({
    required this.saleItemId,
    required this.quantity,
    required this.restockable,
    this.condition,
  });

  final String saleItemId;
  final int quantity;
  final bool restockable;
  final String? condition;
}

@immutable
class SaleReturnDraft {
  const SaleReturnDraft({
    required this.saleId,
    required this.lines,
    required this.reason,
    required this.idempotencyKey,
    this.note,
  });

  final String saleId;
  final List<SaleReturnLineDraft> lines;
  final String reason;
  final String idempotencyKey;
  final String? note;
}

@immutable
class CompletedSaleReturn {
  const CompletedSaleReturn({
    required this.id,
    required this.returnNumber,
    required this.refundMinor,
    required this.completedAt,
  });

  final String id;
  final String returnNumber;
  final int refundMinor;
  final DateTime completedAt;
}
