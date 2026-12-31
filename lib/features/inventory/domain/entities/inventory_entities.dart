import 'package:flutter/foundation.dart';

import '../../../products/domain/services/expiry_status.dart';

enum StockAdjustmentReasonCode {
  spoilageExpiry('spoilage_expiry', 'Spoilage / expiry'),
  theftShrinkage('theft_shrinkage', 'Theft / shrinkage'),
  damaged('damaged', 'Damaged'),
  internalConsumption('internal_consumption', 'Internal consumption'),
  countCorrection('count_correction', 'Count correction'),
  other('other', 'Other');

  const StockAdjustmentReasonCode(this.code, this.label);
  final String code;
  final String label;

  static StockAdjustmentReasonCode fromCode(String code) {
    for (final value in values) {
      if (value.code == code) return value;
    }
    return other;
  }
}

enum StockMovementType {
  openingBalance('opening_balance', 'Opening balance'),
  adjustmentIncrease('adjustment_increase', 'Adjustment increase'),
  adjustmentDecrease('adjustment_decrease', 'Adjustment decrease'),
  purchaseReceived('purchase_received', 'Purchase received'),
  supplierReturn('supplier_return', 'Supplier return'),
  saleIssued('sale_issued', 'Sale'),
  customerReturn('customer_return', 'Customer return'),
  orderAllocated('order_allocated', 'Order allocated'),
  orderReleased('order_released', 'Order cancelled'),
  transferOut('transfer_out', 'Transfer out'),
  transferIn('transfer_in', 'Transfer in'),
  damaged('damaged', 'Damaged stock'),
  voidRestock('void_restock', 'Void restock');

  const StockMovementType(this.code, this.label);
  final String code;
  final String label;

  bool get increasesStock => switch (this) {
        openingBalance ||
        adjustmentIncrease ||
        purchaseReceived ||
        customerReturn ||
        orderReleased ||
        transferIn ||
        voidRestock =>
          true,
        _ => false,
      };

  static StockMovementType fromCode(String code) {
    for (final type in values) {
      if (type.code == code) return type;
    }
    throw ArgumentError.value(code, 'code', 'Unknown stock movement type.');
  }
}

@immutable
class InventoryItem {
  const InventoryItem({
    required this.variantId,
    required this.productId,
    required this.productName,
    required this.sku,
    required this.unitSymbol,
    required this.quantityOnHand,
    required this.lowStockThreshold,
    required this.costPriceMinor,
    required this.sellingPriceMinor,
    this.variantName,
    this.barcode,
    this.hasExpiry = false,
    this.expiryDate,
  });
  final String variantId;
  final String productId;
  final String productName;
  final String? variantName;
  final String sku;
  final String? barcode;
  final String unitSymbol;
  final int quantityOnHand;
  final int lowStockThreshold;
  final int costPriceMinor;
  final int sellingPriceMinor;
  final bool hasExpiry;
  final DateTime? expiryDate;

  ExpiryStatus get expiryStatus =>
      hasExpiry ? ExpiryRules.statusFor(expiryDate) : ExpiryStatus.none;
  String get displayName => variantName == null || variantName!.trim().isEmpty
      ? productName
      : '$productName · $variantName';
  bool get isOutOfStock => quantityOnHand <= 0;
  bool get isLowStock => quantityOnHand <= lowStockThreshold;
  int get stockValueMinor => quantityOnHand * costPriceMinor;
}

@immutable
class InventorySummary {
  const InventorySummary({
    required this.variantCount,
    required this.totalQuantity,
    required this.lowStockCount,
    required this.outOfStockCount,
    required this.stockValueMinor,
  });
  final int variantCount;
  final int totalQuantity;
  final int lowStockCount;
  final int outOfStockCount;
  final int stockValueMinor;
  factory InventorySummary.fromItems(List<InventoryItem> items) =>
      InventorySummary(
        variantCount: items.length,
        totalQuantity:
            items.fold(0, (total, item) => total + item.quantityOnHand),
        lowStockCount: items.where((item) => item.isLowStock).length,
        outOfStockCount: items.where((item) => item.isOutOfStock).length,
        stockValueMinor:
            items.fold(0, (total, item) => total + item.stockValueMinor),
      );
}

@immutable
class StockMovementDetail {
  const StockMovementDetail({
    required this.id,
    required this.branchId,
    required this.branchName,
    required this.variantId,
    required this.productName,
    required this.sku,
    required this.type,
    required this.quantityDelta,
    required this.quantityAfter,
    required this.createdAt,
    this.variantName,
    this.referenceType,
    this.referenceId,
    this.reason,
    this.reasonCode = 'other',
    this.note,
    this.createdByName,
  });
  final String id;
  final String branchId;
  final String branchName;
  final String variantId;
  final String productName;
  final String? variantName;
  final String sku;
  final StockMovementType type;
  final int quantityDelta;
  final int quantityAfter;
  final String? referenceType;
  final String? referenceId;
  final String? reason;
  final String reasonCode;
  final String? note;
  final String? createdByName;
  final DateTime createdAt;
  String get displayName => variantName == null || variantName!.trim().isEmpty
      ? productName
      : '$productName · $variantName';
}

@immutable
class InventoryBranch {
  const InventoryBranch({
    required this.id,
    required this.name,
    required this.isMain,
  });
  final String id;
  final String name;
  final bool isMain;
}

@immutable
class StockAdjustmentDraft {
  const StockAdjustmentDraft({
    required this.branchId,
    required this.variantId,
    required this.countedQuantity,
    required this.reason,
    this.note,
    this.reasonCode,
  });
  final String branchId;
  final String variantId;
  final int countedQuantity;
  final String reason;
  final String? note;

  /// Null keeps legacy free-text behaviour. New UI always sends a code.
  final String? reasonCode;
}

@immutable
class StockTransferLineDraft {
  const StockTransferLineDraft({
    required this.variantId,
    required this.quantity,
  });
  final String variantId;
  final int quantity;
}

@immutable
class StockTransferDraft {
  const StockTransferDraft({
    required this.sourceBranchId,
    required this.destinationBranchId,
    required this.lines,
    this.note,
  });
  final String sourceBranchId;
  final String destinationBranchId;
  final List<StockTransferLineDraft> lines;
  final String? note;
}
