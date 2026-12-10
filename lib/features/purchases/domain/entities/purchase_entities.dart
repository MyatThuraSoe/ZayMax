import 'package:flutter/foundation.dart';

@immutable
class SupplierSummary {
  const SupplierSummary({
    required this.id,
    required this.name,
    this.contactName,
    this.phone,
  });

  final String id;
  final String name;
  final String? contactName;
  final String? phone;
}

@immutable
class PurchaseProduct {
  const PurchaseProduct({
    required this.variantId,
    required this.productName,
    required this.sku,
    required this.unitCostMinor,
    this.variantName,
  });

  final String variantId;
  final String productName;
  final String? variantName;
  final String sku;
  final int unitCostMinor;

  String get displayName => variantName == null || variantName!.trim().isEmpty
      ? productName
      : '$productName · $variantName';
}

@immutable
class PurchaseLineDraft {
  const PurchaseLineDraft({
    required this.variantId,
    required this.quantity,
    required this.unitCostMinor,
  });

  final String variantId;
  final int quantity;
  final int unitCostMinor;
}

@immutable
class PurchaseDraft {
  const PurchaseDraft({
    required this.branchId,
    required this.supplierId,
    required this.lines,
    required this.idempotencyKey,
    this.supplierInvoiceNumber,
    this.note,
  });

  final String branchId;
  final String supplierId;
  final List<PurchaseLineDraft> lines;
  final String idempotencyKey;
  final String? supplierInvoiceNumber;
  final String? note;
}

@immutable
class PurchaseSummary {
  const PurchaseSummary({
    required this.id,
    required this.purchaseNumber,
    required this.supplierName,
    required this.status,
    required this.totalMinor,
    required this.amountPaidMinor,
    required this.orderedAt,
    this.receivedAt,
  });

  final String id;
  final String purchaseNumber;
  final String supplierName;
  final String status;
  final int totalMinor;
  final int amountPaidMinor;
  final DateTime orderedAt;
  final DateTime? receivedAt;

  int get balanceMinor => totalMinor - amountPaidMinor;
}

@immutable
class PurchasePaymentDraft {
  const PurchasePaymentDraft({
    required this.purchaseId,
    required this.amountMinor,
    this.paymentMethod = 'cash',
    this.reference,
  });

  final String purchaseId;
  final int amountMinor;
  final String paymentMethod;
  final String? reference;
}

@immutable
class SupplierReturnLineDraft {
  const SupplierReturnLineDraft({
    required this.variantId,
    required this.quantity,
    required this.unitCostMinor,
  });

  final String variantId;
  final int quantity;
  final int unitCostMinor;
}

@immutable
class SupplierReturnDraft {
  const SupplierReturnDraft({
    required this.branchId,
    required this.supplierId,
    required this.lines,
    required this.reason,
    required this.idempotencyKey,
    this.purchaseId,
    this.note,
  });

  final String branchId;
  final String supplierId;
  final String? purchaseId;
  final List<SupplierReturnLineDraft> lines;
  final String reason;
  final String idempotencyKey;
  final String? note;
}
