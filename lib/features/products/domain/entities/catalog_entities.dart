import 'package:flutter/foundation.dart';

import '../services/expiry_status.dart';

@immutable
class LookupItem {
  const LookupItem({required this.id, required this.name, this.symbol});
  final String id;
  final String name;
  final String? symbol;
}

@immutable
class ProductVariantDetail {
  const ProductVariantDetail({
    required this.id,
    required this.productId,
    required this.sku,
    required this.costPriceMinor,
    required this.sellingPriceMinor,
    this.name,
    this.wholesalePriceMinor,
    this.barcode,
    this.lowStockThreshold = 5,
    this.isActive = true,
    this.hasExpiry = false,
    this.expiryDate,
  });

  final String id;
  final String productId;
  final String sku;
  final int costPriceMinor;
  final int sellingPriceMinor;
  final String? name;
  final int? wholesalePriceMinor;
  final String? barcode;
  final int lowStockThreshold;
  final bool isActive;
  final bool hasExpiry;
  final DateTime? expiryDate;

  int get marginMinor => sellingPriceMinor - costPriceMinor;

  ExpiryStatus get expiryStatus =>
      hasExpiry ? ExpiryRules.statusFor(expiryDate) : ExpiryStatus.none;
}

@immutable
class ProductDetail {
  const ProductDetail({
    required this.id,
    required this.name,
    required this.unitName,
    required this.hasVariants,
    required this.isActive,
    required this.variants,
    this.description,
    this.categoryId,
    this.categoryName,
    this.brandId,
    this.brandName,
    this.unitId = '',
  });

  final String id;
  final String name;
  final String unitName;
  final bool hasVariants;
  final bool isActive;
  final List<ProductVariantDetail> variants;
  final String? description;
  final String? categoryId;
  final String? categoryName;
  final String? brandId;
  final String? brandName;
  final String unitId;

  int get variantCount => variants.length;

  int? get lowestSellingPriceMinor {
    if (variants.isEmpty) return null;
    return variants
        .map((variant) => variant.sellingPriceMinor)
        .reduce((a, b) => a < b ? a : b);
  }
}

@immutable
class VariantDraft {
  const VariantDraft({
    required this.sku,
    required this.costPriceMinor,
    required this.sellingPriceMinor,
    this.id,
    this.name,
    this.wholesalePriceMinor,
    this.barcode,
    this.lowStockThreshold = 5,
    this.hasExpiry = false,
    this.expiryDate,
  });

  final String sku;
  final int costPriceMinor;
  final int sellingPriceMinor;
  final String? id;
  final String? name;
  final int? wholesalePriceMinor;
  final String? barcode;
  final int lowStockThreshold;
  final bool hasExpiry;
  final DateTime? expiryDate;
}

@immutable
class ProductDraft {
  const ProductDraft({
    required this.name,
    required this.unitId,
    required this.variants,
    this.id,
    this.description,
    this.categoryId,
    this.brandId,
    this.hasVariants = false,
    this.isActive = true,
  });

  final String name;
  final String unitId;
  final List<VariantDraft> variants;
  final String? id;
  final String? description;
  final String? categoryId;
  final String? brandId;
  final bool hasVariants;
  final bool isActive;
}

@immutable
class PriceChangeSummary {
  const PriceChangeSummary({
    required this.id,
    required this.variantId,
    required this.variantName,
    required this.sku,
    required this.oldCostMinor,
    required this.newCostMinor,
    required this.oldSellingPriceMinor,
    required this.newSellingPriceMinor,
    required this.reason,
    required this.changedByName,
    required this.changedAt,
  });

  final String id;
  final String variantId;
  final String variantName;
  final String sku;
  final int oldCostMinor;
  final int newCostMinor;
  final int oldSellingPriceMinor;
  final int newSellingPriceMinor;
  final String reason;
  final String changedByName;
  final DateTime changedAt;
}
