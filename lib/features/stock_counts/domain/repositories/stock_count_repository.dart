import '../../../../core/utils/result.dart';
import '../entities/stock_count_entities.dart';

abstract interface class StockCountRepository {
  Stream<List<StockCountSheetSummary>> watchSheets({
    required String organizationId,
    String? branchId,
  });

  Stream<StockCountSheetDetail?> watchSheetDetail({
    required String organizationId,
    required String sheetId,
  });

  Future<Result<String>> createSheet({
    required String organizationId,
    required String userId,
    required String deviceId,
    required StockCountDraft draft,
  });

  Future<Result<void>> saveCounts({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String sheetId,
    required List<StockCountCountInput> counts,
  });

  /// Submits a sheet. Returns an [StockCountApprovalResult] when the sheet
  /// auto-approved, or null when it awaits manager approval.
  Future<Result<StockCountApprovalResult?>> submitSheet({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String sheetId,
  });

  Future<Result<StockCountApprovalResult>> approveSheet({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String sheetId,
  });

  Future<Result<void>> rejectSheet({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String sheetId,
    required String reason,
  });

  Future<Result<void>> refreshAbc({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String sheetId,
  });

  /// Creates draft sheets for variants whose ABC class is due for a count.
  /// Returns the created sheet ids (empty when nothing is due).
  Future<Result<List<String>>> generateDueCounts({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String branchId,
  });
}
