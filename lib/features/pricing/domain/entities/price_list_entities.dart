import 'package:flutter/foundation.dart';

@immutable
class PriceListSummary {
  const PriceListSummary({
    required this.id,
    required this.name,
    required this.isActive,
    required this.itemCount,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final bool isActive;
  final int itemCount;
  final DateTime updatedAt;
}

@immutable
class PriceListItemDetail {
  const PriceListItemDetail({
    required this.variantId,
    required this.productName,
    required this.sku,
    required this.priceMinor,
    required this.basePriceMinor,
    this.variantName,
  });

  final String variantId;
  final String productName;
  final String? variantName;
  final String sku;
  final int priceMinor;
  final int basePriceMinor;

  String get displayName => variantName == null || variantName!.trim().isEmpty
      ? productName
      : '$productName - $variantName';
}

@immutable
class PriceListDetail {
  const PriceListDetail({
    required this.id,
    required this.name,
    required this.isActive,
    required this.items,
  });

  final String id;
  final String name;
  final bool isActive;
  final List<PriceListItemDetail> items;
}

@immutable
class PriceListItemDraft {
  const PriceListItemDraft({
    required this.variantId,
    required this.priceMinor,
  });

  final String variantId;
  final int priceMinor;
}

@immutable
class PriceListDraft {
  const PriceListDraft({
    this.id,
    required this.name,
    this.isActive = false,
    required this.items,
  });

  final String? id;
  final String name;
  final bool isActive;
  final List<PriceListItemDraft> items;
}
