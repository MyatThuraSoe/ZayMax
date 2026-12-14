import '../../../../core/utils/result.dart';
import '../entities/shop_info_entities.dart';

abstract interface class ShopInfoRepository {
  Stream<ShopInfo?> watchShopInfo(String organizationId);

  Future<Result<void>> saveShopInfo({
    required String organizationId,
    required String userId,
    required ShopInfoDraft draft,
  });

  Future<Result<String>> saveLogo({
    required String organizationId,
    required String userId,
    required String sourcePath,
  });

  Future<Result<void>> removeLogo({
    required String organizationId,
    required String userId,
  });
}
