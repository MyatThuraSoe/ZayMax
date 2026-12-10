import '../../../../core/utils/result.dart';
import '../entities/delivery_entities.dart';

abstract interface class DeliveryRepository {
  Stream<List<DeliverySummary>> watchDeliveries({
    required String organizationId,
    String? branchId,
  });
  Future<DeliveryNote?> deliveryNote({
    required String organizationId,
    required String deliveryId,
  });
  Future<Result<String>> createDelivery({
    required String organizationId,
    required String userId,
    required DeliveryDraft draft,
  });
  Future<Result<void>> setStatus({
    required String organizationId,
    required String userId,
    required String deliveryId,
    required DeliveryStatus status,
  });
}
