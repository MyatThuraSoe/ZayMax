import '../../../../core/utils/result.dart';
import '../entities/promotion_entities.dart';

abstract interface class PromotionRepository {
  Stream<List<Promotion>> watchPromotions(String organizationId);

  Future<Result<String>> savePromotion({
    required String organizationId,
    required String userId,
    required String deviceId,
    required PromotionDraft draft,
  });

  Future<Result<void>> setActive({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String promotionId,
    required bool isActive,
  });

  Future<Result<void>> deletePromotion({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String promotionId,
  });

  Future<Result<void>> restorePromotion({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String promotionId,
  });
}
