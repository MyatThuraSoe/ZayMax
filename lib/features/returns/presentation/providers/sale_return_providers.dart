import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/app_failure.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/utils/result.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../data/sale_return_repository_impl.dart';
import '../../domain/entities/sale_return_entities.dart';
import '../../domain/repositories/sale_return_repository.dart';

final saleReturnRepositoryProvider = Provider<SaleReturnRepository>((ref) {
  return SaleReturnRepositoryImpl(ref.watch(appDatabaseProvider));
});

final returnableSaleProvider =
    FutureProvider.family<ReturnableSale?, String>((ref, saleId) {
  final organizationId = ref.watch(sessionControllerProvider).business?.id;
  if (organizationId == null) return Future.value();
  return ref.watch(saleReturnRepositoryProvider).returnableSale(
        organizationId: organizationId,
        saleId: saleId,
      );
});

class SaleReturnActions {
  SaleReturnActions(this._ref);
  final Ref _ref;
  final Uuid _uuid = const Uuid();

  Future<Result<CompletedSaleReturn>> complete({
    required String saleId,
    required List<SaleReturnLineDraft> lines,
    required String reason,
    String? note,
    String? idempotencyKey,
  }) async {
    final session = _ref.read(sessionControllerProvider);
    final organizationId = session.business?.id;
    final userId = session.user?.id;
    if (organizationId == null || userId == null) {
      return const FailureResult(
        PermissionFailure('Select a business before processing a return.'),
      );
    }
    if (!session.can(ZxPermission.refundTransactions.code)) {
      return const FailureResult(
        PermissionFailure('You are not allowed to refund transactions.'),
      );
    }

    final repository = _ref.read(saleReturnRepositoryProvider);

    // The branch of a return is the branch of the original sale, never the
    // branch the cashier happens to be working in. Checked here so a denied
    // user is told immediately; the repository repeats the check inside its
    // transaction, which remains the authoritative boundary.
    final sale = await repository.returnableSale(
      organizationId: organizationId,
      saleId: saleId,
    );
    if (sale == null) {
      return const FailureResult(NotFoundFailure('Sale was not found.'));
    }
    final branchFailure = _ref
        .read(sessionControllerProvider.notifier)
        .requireBranch(sale.branchId);
    if (branchFailure != null) {
      return FailureResult(branchFailure);
    }

    final deviceId = await _ref
            .read(appDatabaseProvider)
            .getSetting(AppConstants.deviceId) ??
        'local-device';
    return repository.completeCashReturn(
      organizationId: organizationId,
      userId: userId,
      deviceId: deviceId,
      draft: SaleReturnDraft(
        saleId: saleId,
        lines: lines,
        reason: reason,
        note: note,
        idempotencyKey: idempotencyKey ?? _uuid.v4(),
      ),
    );
  }
}

final saleReturnActionsProvider = Provider(SaleReturnActions.new);
