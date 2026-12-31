import '../../../../core/utils/result.dart';
import '../entities/purchase_entities.dart';

abstract interface class PurchaseRepository {
  Stream<List<SupplierSummary>> watchSuppliers({
    required String organizationId,
    String query = '',
    bool includeInactive = false,
  });

  Future<Result<String>> createSupplier({
    required String organizationId,
    required String userId,
    required String name,
    String? contactName,
    String? phone,
    String? email,
    String? address,
  });

  Future<Result<void>> updateSupplier({
    required String organizationId,
    required String userId,
    required String supplierId,
    required String name,
    String? contactName,
    String? phone,
    String? email,
    String? address,
  });

  Future<Result<void>> setSupplierActive({
    required String organizationId,
    required String userId,
    required String supplierId,
    required bool isActive,
  });

  Future<Result<void>> deleteSupplier({
    required String organizationId,
    required String userId,
    required String supplierId,
  });

  Future<Result<void>> restoreSupplier({
    required String organizationId,
    required String userId,
    required String supplierId,
  });

  Stream<List<PurchaseProduct>> watchPurchaseProducts({
    required String organizationId,
    String query = '',
  });

  Stream<List<PurchaseSummary>> watchPurchases({
    required String organizationId,
    String? branchId,
  });

  /// Full line-level view of one purchase, including received and returned
  /// quantities. Returns null when the purchase does not belong to the
  /// organization.
  Future<PurchaseDetail?> purchaseDetail({
    required String organizationId,
    required String purchaseId,
  });

  Future<Result<String>> createPurchase({
    required String organizationId,
    required String userId,
    required String deviceId,
    required PurchaseDraft draft,
  });

  Future<Result<void>> receivePurchase({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String purchaseId,
  });

  Future<Result<void>> receivePurchaseItems({
    required String organizationId,
    required String userId,
    required String deviceId,
    required PurchaseReceiveDraft draft,
  });

  Future<Result<void>> closePurchaseShort({
    required String organizationId,
    required String userId,
    required String deviceId,
    required PurchaseCloseDraft draft,
  });

  Future<Result<String>> addPayment({
    required String organizationId,
    required String userId,
    required PurchasePaymentDraft draft,
  });

  Future<Result<String>> returnToSupplier({
    required String organizationId,
    required String userId,
    required String deviceId,
    required SupplierReturnDraft draft,
  });
}
