import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/sync/providers/sync_providers.dart';
import '../../../../core/utils/result.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../inventory/presentation/providers/inventory_providers.dart';
import '../../data/stock_count_repository_impl.dart';
import '../../domain/entities/stock_count_entities.dart';
import '../../domain/repositories/stock_count_repository.dart';

final stockCountRepositoryProvider = Provider<StockCountRepository>((ref) {
  return StockCountRepositoryImpl(ref.watch(appDatabaseProvider));
});

final stockCountsProvider = StreamProvider<List<StockCountSheetSummary>>((ref) {
  final session = ref.watch(sessionControllerProvider);
  final organizationId = session.business?.id;
  final branchId = ref.watch(activeInventoryBranchIdProvider);
  if (organizationId == null) return Stream.value(const []);
  return ref.watch(stockCountRepositoryProvider).watchSheets(
        organizationId: organizationId,
        branchId: branchId,
      );
});

final stockCountDetailProvider =
    StreamProvider.family<StockCountSheetDetail?, String>((ref, sheetId) {
  final organizationId = ref.watch(sessionControllerProvider).business?.id;
  if (organizationId == null) return Stream.value(null);
  return ref.watch(stockCountRepositoryProvider).watchSheetDetail(
        organizationId: organizationId,
        sheetId: sheetId,
      );
});

class StockCountActions {
  StockCountActions(this._ref);
  final Ref _ref;

  Future<String> _deviceId() => _ref.read(deviceIdentityProvider).getOrCreate();

  Result<({String organizationId, String userId})> _guard() {
    final session = _ref.read(sessionControllerProvider);
    final organizationId = session.business?.id;
    final userId = session.user?.id;
    if (organizationId == null || userId == null) {
      return const FailureResult(
        PermissionFailure('Select a business before managing stock counts.'),
      );
    }
    if (!session.can(ZxPermission.manageStockCounts.code)) {
      return const FailureResult(
        PermissionFailure('You are not allowed to manage stock counts.'),
      );
    }
    return Success((organizationId: organizationId, userId: userId));
  }

  Future<Result<String>> createSheet(StockCountDraft draft) async {
    final guard = _guard();
    if (guard is FailureResult<({String organizationId, String userId})>) {
      return FailureResult(guard.failure);
    }
    final scope =
        (guard as Success<({String organizationId, String userId})>).value;
    final deviceId = await _deviceId();
    return _ref.read(stockCountRepositoryProvider).createSheet(
          organizationId: scope.organizationId,
          userId: scope.userId,
          deviceId: deviceId,
          draft: draft,
        );
  }

  Future<Result<void>> saveCounts(
    String sheetId,
    List<StockCountCountInput> counts,
  ) async {
    final guard = _guard();
    if (guard is FailureResult<({String organizationId, String userId})>) {
      return FailureResult(guard.failure);
    }
    final scope =
        (guard as Success<({String organizationId, String userId})>).value;
    final deviceId = await _deviceId();
    return _ref.read(stockCountRepositoryProvider).saveCounts(
          organizationId: scope.organizationId,
          userId: scope.userId,
          deviceId: deviceId,
          sheetId: sheetId,
          counts: counts,
        );
  }

  Future<Result<StockCountApprovalResult?>> submitSheet(String sheetId) async {
    final guard = _guard();
    if (guard is FailureResult<({String organizationId, String userId})>) {
      return FailureResult(guard.failure);
    }
    final scope =
        (guard as Success<({String organizationId, String userId})>).value;
    final deviceId = await _deviceId();
    return _ref.read(stockCountRepositoryProvider).submitSheet(
          organizationId: scope.organizationId,
          userId: scope.userId,
          deviceId: deviceId,
          sheetId: sheetId,
        );
  }

  Future<Result<StockCountApprovalResult>> approveSheet(String sheetId) async {
    final guard = _guard();
    if (guard is FailureResult<({String organizationId, String userId})>) {
      return FailureResult(guard.failure);
    }
    final scope =
        (guard as Success<({String organizationId, String userId})>).value;
    final deviceId = await _deviceId();
    return _ref.read(stockCountRepositoryProvider).approveSheet(
          organizationId: scope.organizationId,
          userId: scope.userId,
          deviceId: deviceId,
          sheetId: sheetId,
        );
  }

  Future<Result<void>> rejectSheet(String sheetId, String reason) async {
    final guard = _guard();
    if (guard is FailureResult<({String organizationId, String userId})>) {
      return FailureResult(guard.failure);
    }
    final scope =
        (guard as Success<({String organizationId, String userId})>).value;
    final deviceId = await _deviceId();
    return _ref.read(stockCountRepositoryProvider).rejectSheet(
          organizationId: scope.organizationId,
          userId: scope.userId,
          deviceId: deviceId,
          sheetId: sheetId,
          reason: reason,
        );
  }

  Future<Result<void>> refreshAbc(String sheetId) async {
    final guard = _guard();
    if (guard is FailureResult<({String organizationId, String userId})>) {
      return FailureResult(guard.failure);
    }
    final scope =
        (guard as Success<({String organizationId, String userId})>).value;
    final deviceId = await _deviceId();
    return _ref.read(stockCountRepositoryProvider).refreshAbc(
          organizationId: scope.organizationId,
          userId: scope.userId,
          deviceId: deviceId,
          sheetId: sheetId,
        );
  }

  Future<Result<List<String>>> generateDueCounts(String branchId) async {
    final guard = _guard();
    if (guard is FailureResult<({String organizationId, String userId})>) {
      return FailureResult(guard.failure);
    }
    final scope =
        (guard as Success<({String organizationId, String userId})>).value;
    final deviceId = await _deviceId();
    return _ref.read(stockCountRepositoryProvider).generateDueCounts(
          organizationId: scope.organizationId,
          userId: scope.userId,
          deviceId: deviceId,
          branchId: branchId,
        );
  }
}

final stockCountActionsProvider = Provider(StockCountActions.new);
