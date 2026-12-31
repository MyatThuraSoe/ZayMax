import '../entities/promotion_entities.dart';

/// Pure promotion evaluation. Only one promotion applies per sale line (the
/// best saving); promotions never stack with each other.
abstract final class PromotionRules {
  static PromotionApplication? bestPromotion({
    required List<Promotion> promotions,
    required String productId,
    String? categoryId,
    required int quantity,
    required int unitPriceMinor,
    DateTime? now,
  }) {
    if (quantity <= 0 || unitPriceMinor <= 0) return null;
    final at = now ?? DateTime.now();
    PromotionApplication? best;
    for (final promotion in promotions) {
      if (!promotion.isActive || promotion.deletedAt != null) continue;
      if (!promotion.isInDate(at)) continue;
      if (!_matches(promotion, productId: productId, categoryId: categoryId)) {
        continue;
      }
      final saving = bestSavingForPromotion(
        promotion: promotion,
        quantity: quantity,
        unitPriceMinor: unitPriceMinor,
      );
      if (saving == null) continue;
      final application = PromotionApplication(
        promotionId: promotion.id,
        promotionName: promotion.name,
        tierMinQty: saving.tierMinQty,
        savingMinor: saving.savingMinor,
      );
      if (best == null ||
          application.savingMinor > best.savingMinor ||
          (application.savingMinor == best.savingMinor &&
              promotion.priority > _priorityOf(promotions, best.promotionId))) {
        best = application;
      }
    }
    return best;
  }

  static int _priorityOf(List<Promotion> promotions, String promotionId) {
    for (final promotion in promotions) {
      if (promotion.id == promotionId) return promotion.priority;
    }
    return 0;
  }

  /// Returns the best tier for a single promotion, or null when no tier applies.
  static ({int tierMinQty, int savingMinor})? bestSavingForPromotion({
    required Promotion promotion,
    required int quantity,
    required int unitPriceMinor,
  }) {
    if (quantity <= 0 || unitPriceMinor <= 0) return null;
    final lineGross = unitPriceMinor * quantity;
    ({int tierMinQty, int savingMinor})? best;
    for (final tier in promotion.tiers) {
      if (tier.minQty <= 0 || tier.value <= 0) continue;
      if (quantity < tier.minQty) continue;
      final int rawSaving;
      if (promotion.type == PromotionType.percentageOff) {
        if (tier.value > 10000) continue;
        rawSaving = (lineGross * tier.value) ~/ 10000;
      } else {
        rawSaving = tier.value * quantity;
      }
      final saving = rawSaving > lineGross ? lineGross : rawSaving;
      if (saving <= 0) continue;
      if (best == null ||
          saving > best.savingMinor ||
          (saving == best.savingMinor && tier.minQty > best.tierMinQty)) {
        best = (tierMinQty: tier.minQty, savingMinor: saving);
      }
    }
    return best;
  }

  static bool _matches(
    Promotion promotion, {
    required String productId,
    required String? categoryId,
  }) {
    return switch (promotion.scope) {
      PromotionScope.all => true,
      PromotionScope.product => promotion.scopeId == productId,
      PromotionScope.category =>
        categoryId != null && promotion.scopeId == categoryId,
    };
  }
}
