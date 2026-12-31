import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/sync/providers/sync_providers.dart';
import '../../../../core/undo/undo_service.dart';
import '../../../../core/utils/result.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../data/promotion_repository_impl.dart';
import '../../domain/entities/promotion_entities.dart';
import '../../domain/repositories/promotion_repository.dart';

final promotionRepositoryProvider = Provider<PromotionRepository>((ref) {
  return PromotionRepositoryImpl(ref.watch(appDatabaseProvider));
});

final promotionsProvider = StreamProvider<List<Promotion>>((ref) {
  final organizationId = ref.watch(sessionControllerProvider).business?.id;
  if (organizationId == null) return Stream.value(const []);
  final hidden = ref.watch(undoControllerProvider);
  return ref
      .watch(promotionRepositoryProvider)
      .watchPromotions(organizationId)
      .map(
        (items) => items
            .where((item) => !hidden.contains('promotion:${item.id}'))
            .toList(),
      );
});

class PromotionActions {
  PromotionActions(this._ref);
  final Ref _ref;

  Future<String> _deviceId() => _ref.read(deviceIdentityProvider).getOrCreate();

  Result<({String organizationId, String userId})> _guard() {
    final session = _ref.read(sessionControllerProvider);
    final organizationId = session.business?.id;
    final userId = session.user?.id;
    if (organizationId == null || userId == null) {
      return const FailureResult(
        PermissionFailure('Select a business before managing promotions.'),
      );
    }
    if (!session.can(ZxPermission.managePromotions.code)) {
      return const FailureResult(
        PermissionFailure('You are not allowed to manage promotions.'),
      );
    }
    return Success((organizationId: organizationId, userId: userId));
  }

  Future<Result<String>> save(PromotionDraft draft) async {
    final guard = _guard();
    if (guard is FailureResult<({String organizationId, String userId})>) {
      return FailureResult(guard.failure);
    }
    final scope =
        (guard as Success<({String organizationId, String userId})>).value;
    final deviceId = await _deviceId();
    return _ref.read(promotionRepositoryProvider).savePromotion(
          organizationId: scope.organizationId,
          userId: scope.userId,
          deviceId: deviceId,
          draft: draft,
        );
  }

  Future<Result<void>> setActive(String promotionId, bool isActive) async {
    final guard = _guard();
    if (guard is FailureResult<({String organizationId, String userId})>) {
      return FailureResult(guard.failure);
    }
    final scope =
        (guard as Success<({String organizationId, String userId})>).value;
    final deviceId = await _deviceId();
    return _ref.read(promotionRepositoryProvider).setActive(
          organizationId: scope.organizationId,
          userId: scope.userId,
          deviceId: deviceId,
          promotionId: promotionId,
          isActive: isActive,
        );
  }

  Future<Result<void>> delete(String promotionId) async {
    final guard = _guard();
    if (guard is FailureResult<({String organizationId, String userId})>) {
      return FailureResult(guard.failure);
    }
    final scope =
        (guard as Success<({String organizationId, String userId})>).value;
    final deviceId = await _deviceId();
    return _ref.read(promotionRepositoryProvider).deletePromotion(
          organizationId: scope.organizationId,
          userId: scope.userId,
          deviceId: deviceId,
          promotionId: promotionId,
        );
  }

  Future<Result<void>> restore(String promotionId) async {
    final guard = _guard();
    if (guard is FailureResult<({String organizationId, String userId})>) {
      return FailureResult(guard.failure);
    }
    final scope =
        (guard as Success<({String organizationId, String userId})>).value;
    final deviceId = await _deviceId();
    return _ref.read(promotionRepositoryProvider).restorePromotion(
          organizationId: scope.organizationId,
          userId: scope.userId,
          deviceId: deviceId,
          promotionId: promotionId,
        );
  }
}

final promotionActionsProvider = Provider(PromotionActions.new);
