import '../../../../core/utils/result.dart';
import '../entities/sales_entities.dart';

abstract interface class SalesRepository {
  Stream<List<PosProduct>> watchPosProducts({
    required String organizationId,
    required String branchId,
    String query = '',
  });

  Stream<List<CustomerSummary>> watchCustomers({
    required String organizationId,
    String query = '',
  });

  Future<Result<String>> createCustomer({
    required String organizationId,
    required String name,
    String? phone,
  });

  Future<Result<CompletedSale>> completeCashSale({
    required String organizationId,
    required String userId,
    required String deviceId,
    required SaleDraft draft,
  });

  Stream<List<SaleSummary>> watchSales({
    required String organizationId,
    String? branchId,
    String query = '',
    DateTime? from,
    DateTime? through,
    int limit = 50,
    int offset = 0,
  });

  Stream<DailySalesSummary> watchDailySummary({
    required String organizationId,
    required String branchId,
    required DateTime day,
  });

  Future<SaleReceipt?> saleReceipt({
    required String organizationId,
    required String saleId,
  });

  Future<Result<void>> voidSale({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String saleId,
    required String reason,
  });
}
