import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/utils/result.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../data/delivery_repository_impl.dart';
import '../../domain/entities/delivery_entities.dart';
import '../../domain/repositories/delivery_repository.dart';

final deliveryRepositoryProvider = Provider<DeliveryRepository>((ref) {
  return DeliveryRepositoryImpl(ref.watch(appDatabaseProvider));
});

final deliveriesProvider = StreamProvider<List<DeliverySummary>>((ref) {
  final session = ref.watch(sessionControllerProvider);
  final organizationId = session.business?.id;
  if (organizationId == null) return Stream.value(const []);
  return ref.watch(deliveryRepositoryProvider).watchDeliveries(
        organizationId: organizationId,
        branchId: session.branch?.id,
      );
});

final deliveryNoteProvider =
    FutureProvider.family<DeliveryNote?, String>((ref, deliveryId) {
  final organizationId = ref.watch(sessionControllerProvider).business?.id;
  if (organizationId == null) return Future.value();
  ref.watch(deliveriesProvider);
  return ref.watch(deliveryRepositoryProvider).deliveryNote(
        organizationId: organizationId,
        deliveryId: deliveryId,
      );
});

class DeliveryActions {
  DeliveryActions(this._ref);
  final Ref _ref;

  Future<Result<String>> create(DeliveryDraft draft) {
    final session = _ref.read(sessionControllerProvider);
    final organizationId = session.business?.id;
    final userId = session.user?.id;
    if (organizationId == null ||
        userId == null ||
        !session.can(ZxPermission.manageDeliveries.code)) {
      return Future.value(
        const FailureResult(
          PermissionFailure('You are not allowed to manage deliveries.'),
        ),
      );
    }
    return _ref.read(deliveryRepositoryProvider).createDelivery(
          organizationId: organizationId,
          userId: userId,
          draft: draft,
        );
  }

  Future<Result<void>> setStatus(String deliveryId, DeliveryStatus status) {
    final session = _ref.read(sessionControllerProvider);
    final organizationId = session.business?.id;
    final userId = session.user?.id;
    if (organizationId == null ||
        userId == null ||
        !session.can(ZxPermission.manageDeliveries.code)) {
      return Future.value(
        const FailureResult(
          PermissionFailure('You are not allowed to manage deliveries.'),
        ),
      );
    }
    return _ref.read(deliveryRepositoryProvider).setStatus(
          organizationId: organizationId,
          userId: userId,
          deliveryId: deliveryId,
          status: status,
        );
  }
}

final deliveryActionsProvider = Provider(DeliveryActions.new);
