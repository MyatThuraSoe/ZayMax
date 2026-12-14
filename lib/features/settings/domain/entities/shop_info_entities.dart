import 'package:flutter/foundation.dart';

enum ShopType {
  miniMart('MINI_MART', 'Mini mart'),
  grocery('GROCERY', 'Grocery'),
  pharmacy('PHARMACY', 'Pharmacy'),
  furniture('FURNITURE_SHOP', 'Furniture shop'),
  electronics('ELECTRONICS', 'Electronics'),
  clothing('CLOTHING', 'Clothing'),
  restaurant('RESTAURANT', 'Restaurant'),
  other('OTHER', 'Other');

  const ShopType(this.code, this.label);
  final String code;
  final String label;

  static ShopType fromCode(String code) =>
      values.firstWhere(
        (value) => value.code == code,
        orElse: () => ShopType.other,
      );
}

enum ShopDiscountType {
  percentage('PERCENTAGE', 'Percentage'),
  fixed('FIXED', 'Fixed amount'),
  amount('AMOUNT', 'Amount mode');

  const ShopDiscountType(this.code, this.label);
  final String code;
  final String label;

  static ShopDiscountType fromCode(String code) =>
      values.firstWhere(
        (value) => value.code == code,
        orElse: () => ShopDiscountType.percentage,
      );
}

@immutable
class ShopInfo {
  const ShopInfo({
    required this.id,
    required this.name,
    required this.shopType,
    required this.currencyCode,
    required this.taxPercentage,
    required this.discountEnabled,
    required this.discountType,
    required this.discountValue,
    this.address,
    this.phone,
    this.email,
    this.logoPath,
  });

  final String id;
  final String name;
  final ShopType shopType;
  final String currencyCode;
  final double taxPercentage;
  final bool discountEnabled;
  final ShopDiscountType discountType;
  final double discountValue;
  final String? address;
  final String? phone;
  final String? email;
  final String? logoPath;
}

@immutable
class ShopInfoDraft {
  const ShopInfoDraft({
    required this.name,
    required this.shopType,
    required this.currencyCode,
    required this.taxPercentage,
    required this.discountEnabled,
    required this.discountType,
    required this.discountValue,
    this.address,
    this.phone,
    this.email,
  });

  final String name;
  final ShopType shopType;
  final String currencyCode;
  final double taxPercentage;
  final bool discountEnabled;
  final ShopDiscountType discountType;
  final double discountValue;
  final String? address;
  final String? phone;
  final String? email;
}
