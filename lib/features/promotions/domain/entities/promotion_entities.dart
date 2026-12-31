import 'package:flutter/foundation.dart';

enum PromotionType {
  percentageOff('percentage_off', 'Percentage off'),
  fixedOffPerUnit('fixed_off_per_unit', 'Fixed amount off per unit');

  const PromotionType(this.code, this.label);
  final String code;
  final String label;

  static PromotionType fromCode(String code) => values.firstWhere(
        (value) => value.code == code,
        orElse: () => throw ArgumentError.value(code, 'code'),
      );
}

enum PromotionScope {
  all('all', 'All products'),
  product('product', 'Product'),
  category('category', 'Category');

  const PromotionScope(this.code, this.label);
  final String code;
  final String label;

  static PromotionScope fromCode(String code) => values.firstWhere(
        (value) => value.code == code,
        orElse: () => throw ArgumentError.value(code, 'code'),
      );
}

@immutable
class PromotionTier {
  const PromotionTier({
    this.id,
    required this.minQty,
    required this.value,
  });

  final String? id;

  /// Minimum quantity in the cart line for this tier to apply.
  final int minQty;

  /// Basis points for percentage promotions, minor units for fixed ones.
  final int value;
}

@immutable
class Promotion {
  const Promotion({
    required this.id,
    required this.name,
    required this.type,
    required this.scope,
    required this.startsAt,
    required this.endsAt,
    required this.isActive,
    required this.priority,
    required this.tiers,
    this.scopeId,
    this.scopeName,
    this.deletedAt,
  });

  final String id;
  final String name;
  final PromotionType type;
  final PromotionScope scope;
  final String? scopeId;
  final String? scopeName;
  final DateTime startsAt;
  final DateTime endsAt;
  final bool isActive;
  final int priority;
  final List<PromotionTier> tiers;
  final DateTime? deletedAt;

  bool isInDate(DateTime now) =>
      !now.isBefore(startsAt) && !now.isAfter(endsAt);
}

@immutable
class PromotionDraft {
  const PromotionDraft({
    this.id,
    required this.name,
    required this.type,
    required this.scope,
    this.scopeId,
    required this.startsAt,
    required this.endsAt,
    this.isActive = true,
    this.priority = 0,
    required this.tiers,
  });

  final String? id;
  final String name;
  final PromotionType type;
  final PromotionScope scope;
  final String? scopeId;
  final DateTime startsAt;
  final DateTime endsAt;
  final bool isActive;
  final int priority;
  final List<PromotionTier> tiers;
}

/// The promotion (and tier) that gives the best saving on one cart line.
@immutable
class PromotionApplication {
  const PromotionApplication({
    required this.promotionId,
    required this.promotionName,
    required this.tierMinQty,
    required this.savingMinor,
  });

  final String promotionId;
  final String promotionName;
  final int tierMinQty;
  final int savingMinor;
}
