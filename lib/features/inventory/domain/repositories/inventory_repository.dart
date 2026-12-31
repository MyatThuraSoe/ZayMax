import '../../../../core/utils/result.dart';
import '../entities/inventory_entities.dart';

abstract interface class InventoryRepository {
  Stream<List<InventoryItem>> watchInventory({
    required String organizationId,
    required String branchId,
    String query = '',
    bool lowStockOnly = false,
  });

  Stream<List<StockMovementDetail>> watchMovements({
    required String organizationId,
    String? branchId,
    String? variantId,
    StockMovementType? type,
  });

  Stream<List<InventoryBranch>> watchBranches(String organizationId);

  Future<Result<String>> applyAdjustment({
    required String organizationId,
    required String userId,
    required String deviceId,
    required StockAdjustmentDraft draft,
  });

  Future<Result<String>> transferStock({
    required String organizationId,
    required String userId,
    required String deviceId,
    required StockTransferDraft draft,
  });

  /// Variants with stock on hand expiring within [withinDays] (including
  /// already expired stock). Used by the Expiring soon card and report.
  Future<List<InventoryItem>> expiringStock({
    required String organizationId,
    required String branchId,
    int withinDays = 30,
  });
}
