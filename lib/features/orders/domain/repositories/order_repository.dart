import '../../../../core/utils/result.dart';
import '../entities/order_entities.dart';

abstract interface class OrderRepository {
  Stream<List<OrderProduct>> watchProducts({
    required String organizationId,
    required String branchId,
    String query = '',
  });
  Stream<List<OrderSummary>> watchOrders({
    required String organizationId,
    String? branchId,
  });
  Future<OrderDetail?> orderDetail({
    required String organizationId,
    required String orderId,
  });
  Future<Result<String>> createOrder({
    required String organizationId,
    required String userId,
    required OrderDraft draft,
  });
  Future<Result<void>> transition({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String orderId,
    required OrderStatus status,
  });
  Future<Result<void>> recordPayment({
    required String organizationId,
    required String userId,
    required String orderId,
    required int amountMinor,
    required String idempotencyKey,
  });
}
