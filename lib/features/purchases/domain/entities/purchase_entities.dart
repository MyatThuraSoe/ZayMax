import 'package:flutter/foundation.dart';

@immutable
class SupplierSummary {
  const SupplierSummary({
    required this.id,
    required this.name,
    this.contactName,
    this.phone,
    this.email,
    this.address,
    this.isActive = true,
    this.purchaseCount = 0,
    this.totalPurchasedMinor = 0,
    this.amountPaidMinor = 0,
    this.returnedMinor = 0,
  });

  final String id;
  final String name;
  final String? contactName;
  final String? phone;
  final String? email;
  final String? address;
  final bool isActive;
  final int purchaseCount;
  final int totalPurchasedMinor;
  final int amountPaidMinor;
  final int returnedMinor;

  int get balanceMinor => totalPurchasedMinor - amountPaidMinor - returnedMinor;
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

/// A single line of a purchase, enriched with how much has been received and
/// how much has already been returned to the supplier. Used by the detail and
/// supplier-return screens, which need per-variant quantities that the flat
/// [PurchaseSummary] header does not carry.
@immutable
class PurchaseDetailLine {
  const PurchaseDetailLine({
    required this.variantId,
    required this.displayName,
    required this.sku,
    required this.quantityOrdered,
    required this.quantityReceived,
    required this.quantityReturned,
    required this.unitCostMinor,
    this.lineTotalOverrideMinor,
  });

  final String variantId;
  final String displayName;
  final String sku;
  final int quantityOrdered;
  final int quantityReceived;
  final int quantityReturned;
  final int unitCostMinor;
  final int? lineTotalOverrideMinor;

  /// Units still eligible to be returned to the supplier.
  int get returnableQuantity => quantityReceived - quantityReturned;

  int get lineTotalMinor =>
      lineTotalOverrideMinor ?? unitCostMinor * quantityOrdered;
}

@immutable
class PurchaseDetail {
  const PurchaseDetail({
    required this.id,
    required this.purchaseNumber,
    required this.branchId,
    required this.supplierId,
    required this.supplierName,
    required this.status,
    required this.lines,
    this.closeReason,
  });

  final String id;
  final String purchaseNumber;
  final String branchId;
  final String supplierId;
  final String supplierName;
  final String status;
  final List<PurchaseDetailLine> lines;
  final String? closeReason;
}

@immutable
class PurchasePaymentDraft {
  const PurchasePaymentDraft({
    required this.purchaseId,
    required this.amountMinor,
    required this.idempotencyKey,
    this.paymentMethod = 'cash',
    this.reference,
  });

  final String purchaseId;
  final int amountMinor;
  final String idempotencyKey;
  final String paymentMethod;
  final String? reference;
}

@immutable
class PurchaseReceiveLineDraft {
  const PurchaseReceiveLineDraft({
    required this.variantId,
    required this.quantity,
  });

  final String variantId;
  final int quantity;
}

@immutable
class PurchaseReceiveDraft {
  const PurchaseReceiveDraft({
    required this.purchaseId,
    required this.lines,
    required this.idempotencyKey,
  });

  final String purchaseId;
  final List<PurchaseReceiveLineDraft> lines;
  final String idempotencyKey;
}

@immutable
class PurchaseCloseDraft {
  const PurchaseCloseDraft({
    required this.purchaseId,
    required this.reason,
    required this.idempotencyKey,
  });

  final String purchaseId;
  final String reason;
  final String idempotencyKey;
}

typedef PurchaseShortCloseDraft = PurchaseCloseDraft;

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
    this.reimbursementMinor = 0,
    this.settlementType = SupplierReturnSettlement.none,
  });

  final String branchId;
  final String supplierId;
  final String? purchaseId;
  final List<SupplierReturnLineDraft> lines;
  final String reason;
  final String idempotencyKey;
  final String? note;
  final int reimbursementMinor;
  final SupplierReturnSettlement settlementType;
}

enum SupplierReturnSettlement {
  none('none'),
  reimbursement('reimbursement'),
  credit('credit');

  const SupplierReturnSettlement(this.code);
  final String code;
}
