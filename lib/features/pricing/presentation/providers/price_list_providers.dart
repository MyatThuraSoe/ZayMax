import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/sync/providers/sync_providers.dart';
import '../../../../core/undo/undo_service.dart';
import '../../../../core/utils/result.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../data/price_list_repository_impl.dart';
import '../../domain/entities/price_list_entities.dart';
import '../../domain/repositories/price_list_repository.dart';

final priceListRepositoryProvider = Provider<PriceListRepository>((ref) {
  return PriceListRepositoryImpl(ref.watch(appDatabaseProvider));
});

final priceListsProvider = StreamProvider<List<PriceListSummary>>((ref) {
  final organizationId = ref.watch(sessionControllerProvider).business?.id;
  if (organizationId == null) return Stream.value(const []);
  final hidden = ref.watch(undoControllerProvider);
  return ref
      .watch(priceListRepositoryProvider)
      .watchPriceLists(organizationId)
      .map(
        (items) => items
            .where((item) => !hidden.contains('priceList:${item.id}'))
            .toList(),
      );
});

final priceListDetailProvider =
    FutureProvider.family<PriceListDetail?, String>((ref, priceListId) {
  final organizationId = ref.watch(sessionControllerProvider).business?.id;
  if (organizationId == null) return Future.value();
  return ref.watch(priceListRepositoryProvider).priceListDetail(
        organizationId: organizationId,
        priceListId: priceListId,
      );
});

final priceListPricesProvider = StreamProvider.family<Map<String, int>,
    ({String organizationId, String priceListId})>((ref, key) {
  return ref.watch(priceListRepositoryProvider).watchPriceListPrices(
        organizationId: key.organizationId,
        priceListId: key.priceListId,
      );
});

class PriceListActions {
  PriceListActions(this._ref);
  final Ref _ref;

  Future<String> _deviceId() => _ref.read(deviceIdentityProvider).getOrCreate();

  Result<({String organizationId, String userId})> _guard() {
    final session = _ref.read(sessionControllerProvider);
    final organizationId = session.business?.id;
    final userId = session.user?.id;
    if (organizationId == null || userId == null) {
      return const FailureResult(
        PermissionFailure('Select a business before managing price lists.'),
      );
    }
    if (!session.can(ZxPermission.managePriceLists.code)) {
      return const FailureResult(
        PermissionFailure('You are not allowed to manage price lists.'),
      );
    }
    return Success((organizationId: organizationId, userId: userId));
  }

  Future<Result<String>> save(PriceListDraft draft) async {
    final guard = _guard();
    if (guard is FailureResult<({String organizationId, String userId})>) {
      return FailureResult(guard.failure);
    }
    final scope =
        (guard as Success<({String organizationId, String userId})>).value;
    final deviceId = await _deviceId();
    return _ref.read(priceListRepositoryProvider).savePriceList(
          organizationId: scope.organizationId,
          userId: scope.userId,
          deviceId: deviceId,
          draft: draft,
        );
  }

  Future<Result<void>> setActive(String priceListId, bool isActive) async {
    final guard = _guard();
    if (guard is FailureResult<({String organizationId, String userId})>) {
      return FailureResult(guard.failure);
    }
    final scope =
        (guard as Success<({String organizationId, String userId})>).value;
    final deviceId = await _deviceId();
    return _ref.read(priceListRepositoryProvider).setActive(
          organizationId: scope.organizationId,
          userId: scope.userId,
          deviceId: deviceId,
          priceListId: priceListId,
          isActive: isActive,
        );
  }

  Future<Result<void>> delete(String priceListId) async {
    final guard = _guard();
    if (guard is FailureResult<({String organizationId, String userId})>) {
      return FailureResult(guard.failure);
    }
    final scope =
        (guard as Success<({String organizationId, String userId})>).value;
    final deviceId = await _deviceId();
    return _ref.read(priceListRepositoryProvider).deletePriceList(
          organizationId: scope.organizationId,
          userId: scope.userId,
          deviceId: deviceId,
          priceListId: priceListId,
        );
  }

  Future<Result<void>> restore(String priceListId) async {
    final guard = _guard();
    if (guard is FailureResult<({String organizationId, String userId})>) {
      return FailureResult(guard.failure);
    }
    final scope =
        (guard as Success<({String organizationId, String userId})>).value;
    final deviceId = await _deviceId();
    return _ref.read(priceListRepositoryProvider).restorePriceList(
          organizationId: scope.organizationId,
          userId: scope.userId,
          deviceId: deviceId,
          priceListId: priceListId,
        );
  }
}

final priceListActionsProvider = Provider(PriceListActions.new);
