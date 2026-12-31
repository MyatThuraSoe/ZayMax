import 'package:flutter_test/flutter_test.dart';
import 'package:zaymax/features/promotions/domain/entities/promotion_entities.dart';
import 'package:zaymax/features/promotions/domain/services/promotion_rules.dart';

void main() {
  final now = DateTime(2026, 6, 15, 12);

  Promotion build({
    String id = 'promo-1',
    PromotionType type = PromotionType.percentageOff,
    PromotionScope scope = PromotionScope.all,
    String? scopeId,
    DateTime? startsAt,
    DateTime? endsAt,
    bool isActive = true,
    int priority = 0,
    DateTime? deletedAt,
    List<PromotionTier>? tiers,
  }) =>
      Promotion(
        id: id,
        name: id,
        type: type,
        scope: scope,
        scopeId: scopeId,
        startsAt: startsAt ?? DateTime(2026, 1, 1),
        endsAt: endsAt ?? DateTime(2026, 12, 31),
        isActive: isActive,
        priority: priority,
        deletedAt: deletedAt,
        tiers: tiers ??
            const [
              PromotionTier(minQty: 1, value: 500),
              PromotionTier(minQty: 5, value: 1000),
            ],
      );

  group('Promotion tier boundaries', () {
    final promo = build();

    test('uses the highest eligible tier at exact quantity boundaries', () {
      expect(
        PromotionRules.bestSavingForPromotion(
          promotion: promo,
          quantity: 4,
          unitPriceMinor: 10000,
        ),
        (tierMinQty: 1, savingMinor: 2000),
      );
      expect(
        PromotionRules.bestSavingForPromotion(
          promotion: promo,
          quantity: 5,
          unitPriceMinor: 10000,
        ),
        (tierMinQty: 5, savingMinor: 5000),
      );
    });

    test('percentage savings truncate to whole minor units', () {
      expect(
        PromotionRules.bestSavingForPromotion(
          promotion: build(
            tiers: const [PromotionTier(minQty: 1, value: 333)],
          ),
          quantity: 3,
          unitPriceMinor: 999,
        ),
        (tierMinQty: 1, savingMinor: 99),
      );
    });

    test('fixed discounts cap at the line gross total', () {
      final fixed = build(
        type: PromotionType.fixedOffPerUnit,
        tiers: const [PromotionTier(minQty: 1, value: 800)],
      );
      expect(
        PromotionRules.bestSavingForPromotion(
          promotion: fixed,
          quantity: 2,
          unitPriceMinor: 500,
        ),
        (tierMinQty: 1, savingMinor: 1000),
      );
    });

    test('picks the best tier when a larger quantity unlocks a bigger tier',
        () {
      final multi = build(
        tiers: const [
          PromotionTier(minQty: 1, value: 1000),
          PromotionTier(minQty: 3, value: 2000),
          PromotionTier(minQty: 10, value: 2500),
        ],
      );
      expect(
        PromotionRules.bestSavingForPromotion(
          promotion: multi,
          quantity: 4,
          unitPriceMinor: 1000,
        ),
        (tierMinQty: 3, savingMinor: 800),
      );
    });
  });

  group('PromotionRules.bestPromotion', () {
    test('ignores inactive, deleted and out-of-date promotions', () {
      final promotions = [
        build(id: 'inactive', isActive: false),
        build(id: 'deleted', deletedAt: now),
        build(
          id: 'expired',
          endsAt: DateTime(2026, 6, 14, 23, 59, 59),
        ),
        build(
          id: 'future',
          startsAt: DateTime(2026, 6, 16),
        ),
      ];
      expect(
        PromotionRules.bestPromotion(
          promotions: promotions,
          productId: 'p1',
          quantity: 5,
          unitPriceMinor: 10000,
          now: now,
        ),
        isNull,
      );
    });

    test('includes promotions whose start and end match now exactly', () {
      final promotion = build(
        id: 'edge',
        startsAt: now,
        endsAt: now,
      );
      expect(
        PromotionRules.bestPromotion(
          promotions: [promotion],
          productId: 'p1',
          quantity: 1,
          unitPriceMinor: 10000,
          now: now,
        )?.promotionId,
        'edge',
      );
    });

    test('matches product and category scopes by id', () {
      final productPromo = build(
        id: 'product-promo',
        scope: PromotionScope.product,
        scopeId: 'p1',
        tiers: const [PromotionTier(minQty: 1, value: 1000)],
      );
      final categoryPromo = build(
        id: 'category-promo',
        scope: PromotionScope.category,
        scopeId: 'c1',
        tiers: const [PromotionTier(minQty: 1, value: 1500)],
      );
      final promotions = [productPromo, categoryPromo];
      expect(
        PromotionRules.bestPromotion(
          promotions: promotions,
          productId: 'p1',
          categoryId: 'c2',
          quantity: 1,
          unitPriceMinor: 10000,
          now: now,
        )?.promotionId,
        'product-promo',
      );
      expect(
        PromotionRules.bestPromotion(
          promotions: promotions,
          productId: 'p2',
          categoryId: 'c1',
          quantity: 1,
          unitPriceMinor: 10000,
          now: now,
        )?.promotionId,
        'category-promo',
      );
      expect(
        PromotionRules.bestPromotion(
          promotions: promotions,
          productId: 'p2',
          quantity: 1,
          unitPriceMinor: 10000,
          now: now,
        ),
        isNull,
      );
    });

    test('applies only the single best promotion, never stacking', () {
      final promotions = [
        build(
          id: 'ten-percent',
          tiers: const [PromotionTier(minQty: 1, value: 1000)],
        ),
        build(
          id: 'fifty-fixed',
          type: PromotionType.fixedOffPerUnit,
          tiers: const [PromotionTier(minQty: 1, value: 1100)],
        ),
      ];
      final result = PromotionRules.bestPromotion(
        promotions: promotions,
        productId: 'p1',
        quantity: 2,
        unitPriceMinor: 10000,
        now: now,
      );
      expect(result?.promotionId, 'fifty-fixed');
      expect(result?.savingMinor, 2200);
      expect(result?.tierMinQty, 1);
    });

    test('breaks equal-saving ties by higher priority', () {
      final promotions = [
        build(
          id: 'low',
          priority: 1,
          tiers: const [PromotionTier(minQty: 1, value: 1000)],
        ),
        build(
          id: 'high',
          priority: 5,
          tiers: const [PromotionTier(minQty: 1, value: 1000)],
        ),
      ];
      expect(
        PromotionRules.bestPromotion(
          promotions: promotions,
          productId: 'p1',
          quantity: 1,
          unitPriceMinor: 10000,
          now: now,
        )?.promotionId,
        'high',
      );
    });
  });
}
