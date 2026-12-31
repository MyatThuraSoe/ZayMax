import 'package:flutter/foundation.dart';

@immutable
class PosProduct {
  const PosProduct({
    required this.variantId,
    required this.productName,
    required this.sku,
    required this.unitSymbol,
    required this.quantityOnHand,
    required this.unitPriceMinor,
    this.variantName,
    this.barcode,
    this.productId = '',
    this.categoryId,
    this.baseUnitPriceMinor,
  });

  final String variantId;
  final String productId;
  final String? categoryId;
  final String productName;
  final String? variantName;
  final String sku;
  final String? barcode;
  final String unitSymbol;
  final int quantityOnHand;
  final int unitPriceMinor;

  /// Variant selling price before any active price list override.
  final int? baseUnitPriceMinor;
  int get basePriceMinor => baseUnitPriceMinor ?? unitPriceMinor;

  PosProduct withUnitPrice(int priceMinor) => PosProduct(
        variantId: variantId,
        productId: productId,
        categoryId: categoryId,
        productName: productName,
        variantName: variantName,
        sku: sku,
        barcode: barcode,
        unitSymbol: unitSymbol,
        quantityOnHand: quantityOnHand,
        baseUnitPriceMinor: basePriceMinor,
        unitPriceMinor: priceMinor,
      );

  String get displayName => variantName == null || variantName!.trim().isEmpty
      ? productName
      : '$productName · $variantName';
}

@immutable
class PosCartLine {
  const PosCartLine({
    required this.product,
    required this.quantity,
  });

  final PosProduct product;
  final int quantity;
  int get lineTotalMinor => product.unitPriceMinor * quantity;

  PosCartLine copyWith({int? quantity}) => PosCartLine(
        product: product,
        quantity: quantity ?? this.quantity,
      );
}

enum SaleDiscountType {
  fixed('fixed', 'Fixed amount'),
  percentage('percentage', 'Percentage');

  const SaleDiscountType(this.code, this.label);
  final String code;
  final String label;
}

@immutable
class SaleDiscountDraft {
  const SaleDiscountDraft({
    required this.type,
    required this.value,
    this.reason,
  });

  final SaleDiscountType type;

  /// Fixed discount: integer minor units. Percentage: basis points, so
  /// 1% = 100, 10% = 1000 and 100% = 10000.
  final int value;
  final String? reason;
}

@immutable
class SaleLineDraft {
  const SaleLineDraft({
    required this.variantId,
    required this.quantity,
    required this.unitPriceMinor,
  });

  final String variantId;
  final int quantity;
  final int unitPriceMinor;
}

enum SalePaymentMethod {
  cash('cash', 'Cash'),
  card('card', 'Card'),
  kbzPay('kbzpay', 'KBZPay'),
  wavePay('wavepay', 'WavePay'),
  ayaPay('ayapay', 'AYA Pay'),
  mobileWallet('mobile_wallet', 'Other mobile wallet'),
  bankTransfer('bank_transfer', 'Bank transfer');

  const SalePaymentMethod(this.code, this.label);
  final String code;
  final String label;
}

@immutable
class SalePaymentDraft {
  const SalePaymentDraft({
    required this.paymentMethod,
    required this.amountMinor,
    this.reference,
  });

  final SalePaymentMethod paymentMethod;
  final int amountMinor;
  final String? reference;
}

@immutable
class SaleDraft {
  const SaleDraft({
    required this.branchId,
    required this.lines,
    required this.tenderedMinor,
    required this.idempotencyKey,
    this.customerId,
    this.discount,
    this.note,
    this.payments = const [],
    this.priceListId,
  });

  final String branchId;
  final List<SaleLineDraft> lines;
  final int tenderedMinor;
  final String idempotencyKey;
  final String? customerId;
  final SaleDiscountDraft? discount;
  final String? note;
  final List<SalePaymentDraft> payments;
  final String? priceListId;
}

@immutable
class CompletedSale {
  const CompletedSale({
    required this.id,
    required this.receiptNumber,
    required this.subtotalMinor,
    required this.discountMinor,
    required this.taxMinor,
    required this.totalMinor,
    required this.amountPaidMinor,
    required this.changeMinor,
    required this.completedAt,
  });

  final String id;
  final String receiptNumber;
  final int subtotalMinor;
  final int discountMinor;
  final int taxMinor;
  final int totalMinor;
  final int amountPaidMinor;
  final int changeMinor;
  final DateTime completedAt;
}

@immutable
class SaleSummary {
  const SaleSummary({
    required this.id,
    required this.receiptNumber,
    required this.status,
    required this.totalMinor,
    required this.itemQuantity,
    required this.completedAt,
    required this.cashierName,
    this.customerName,
  });

  final String id;
  final String receiptNumber;
  final String status;
  final int totalMinor;
  final int itemQuantity;
  final DateTime completedAt;
  final String cashierName;
  final String? customerName;
}

@immutable
class SaleReceiptLine {
  const SaleReceiptLine({
    required this.productName,
    required this.sku,
    required this.quantity,
    required this.unitPriceMinor,
    required this.lineTotalMinor,
    this.variantName,
    this.barcode,
    this.promotionId,
    this.promotionName,
    this.promotionSavingMinor = 0,
  });

  final String productName;
  final String? variantName;
  final String sku;
  final String? barcode;
  final int quantity;
  final int unitPriceMinor;
  final int lineTotalMinor;
  final String? promotionId;
  final String? promotionName;
  final int promotionSavingMinor;

  String get displayName => variantName == null || variantName!.trim().isEmpty
      ? productName
      : '$productName · $variantName';
}

@immutable
class SaleReceipt {
  const SaleReceipt({
    required this.sale,
    required this.organizationName,
    required this.branchName,
    required this.cashierName,
    required this.lines,
    this.status = 'completed',
    this.voidReason,
    this.customerName,
    this.note,
  });

  final CompletedSale sale;
  final String organizationName;
  final String branchName;
  final String cashierName;
  final String? customerName;
  final List<SaleReceiptLine> lines;
  final String status;
  final String? voidReason;
  final String? note;

  bool get isVoided => status == 'voided';

  int get promotionSavingsMinor => lines.fold(
        0,
        (total, line) => total + line.promotionSavingMinor,
      );
}

@immutable
class CustomerSummary {
  const CustomerSummary({
    required this.id,
    required this.name,
    this.phone,
    this.balanceMinor = 0,
    this.creditLimitMinor = 0,
  });

  final String id;
  final String name;
  final String? phone;
  final int balanceMinor;
  final int creditLimitMinor;
}

@immutable
class DailySalesSummary {
  const DailySalesSummary({
    required this.transactionCount,
    required this.revenueMinor,
  });

  final int transactionCount;
  final int revenueMinor;

  static const empty = DailySalesSummary(
    transactionCount: 0,
    revenueMinor: 0,
  );
}
