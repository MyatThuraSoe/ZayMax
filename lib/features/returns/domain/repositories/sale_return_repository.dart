import '../../../../core/utils/result.dart';
import '../entities/sale_return_entities.dart';

abstract interface class SaleReturnRepository {
  Future<ReturnableSale?> returnableSale({
    required String organizationId,
    required String saleId,
  });

  Future<Result<CompletedSaleReturn>> completeCashReturn({
    required String organizationId,
    required String userId,
    required String deviceId,
    required SaleReturnDraft draft,
  });
}
