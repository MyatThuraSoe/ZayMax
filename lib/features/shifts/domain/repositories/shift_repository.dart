import '../../../../core/database/app_database.dart';
import '../../../../core/utils/result.dart';
import '../entities/shift_entities.dart';

abstract interface class ShiftRepository {
  /// The open shift the user may operate at the branch: their own shift, or
  /// any open shift when the branch shares a single drawer.
  Stream<CashShiftRow?> watchOpenShift({
    required String organizationId,
    required String branchId,
    required String userId,
    required bool sharedCashDrawer,
  });

  Stream<int> watchOpenShiftCount({required String organizationId});

  Future<Result<ShiftSummary>> openShift({
    required String organizationId,
    required String branchId,
    required String userId,
    required String deviceId,
    required int openingFloatMinor,
    String? notes,
    String? approverUsername,
    String? approverPassword,
  });

  Stream<ShiftBreakdown> watchBreakdown({
    required String organizationId,
    required String shiftId,
  });

  Future<ShiftBreakdown> breakdown({
    required String organizationId,
    required String shiftId,
  });

  Stream<List<DrawerOperationEntry>> watchDrawerOperations({
    required String organizationId,
    required String shiftId,
  });

  Future<Result<void>> recordDrawerOperation({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String shiftId,
    required DrawerOperationType type,
    required int amountMinor,
    String? note,
  });

  Future<Result<ShiftSummary>> closeShift({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String shiftId,
    required int countedCashMinor,
    String? notes,
  });

  Future<Result<void>> forceCloseShift({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String shiftId,
    required String reason,
  });

  Stream<List<ShiftSummary>> watchShiftHistory({
    required String organizationId,
    required String callerUserId,
    String? branchId,
    String? cashierId,
    ShiftStatus? status,
    DateTime? from,
    DateTime? through,
    int limit = 50,
    int offset = 0,
  });

  Future<bool> hasOpenShift({
    required String organizationId,
    required String userId,
  });
}
