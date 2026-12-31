import '../../../../core/utils/result.dart';
import '../entities/price_list_entities.dart';

abstract interface class PriceListRepository {
  Stream<List<PriceListSummary>> watchPriceLists(String organizationId);

  /// Reactive variantId -> priceMinor map for one price list.
  Stream<Map<String, int>> watchPriceListPrices({
    required String organizationId,
    required String priceListId,
  });

  Future<PriceListDetail?> priceListDetail({
    required String organizationId,
    required String priceListId,
  });

  Future<PriceListDetail?> activePriceList(String organizationId);

  Future<Result<String>> savePriceList({
    required String organizationId,
    required String userId,
    required String deviceId,
    required PriceListDraft draft,
  });

  Future<Result<void>> setActive({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String priceListId,
    required bool isActive,
  });

  Future<Result<void>> deletePriceList({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String priceListId,
  });

  Future<Result<void>> restorePriceList({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String priceListId,
  });
}
