import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/sync/providers/sync_providers.dart';
import '../../../../core/utils/result.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../customers/domain/entities/customer_entities.dart';
import '../../data/order_repository_impl.dart';
import '../../domain/entities/order_entities.dart';
import '../../domain/repositories/order_repository.dart';

final orderRepositoryProvider = Provider<OrderRepository>((ref) {
  return OrderRepositoryImpl(ref.watch(appDatabaseProvider));
});

final orderSearchProvider =
    NotifierProvider<OrderSearch, String>(OrderSearch.new);

class OrderSearch extends Notifier<String> {
  @override
  String build() => '';
  void setQuery(String value) => state = value;
}

final orderProductsProvider = StreamProvider<List<OrderProduct>>((ref) {
  final session = ref.watch(sessionControllerProvider);
  final organizationId = session.business?.id;
  final branchId = session.branch?.id;
  if (organizationId == null || branchId == null) return Stream.value(const []);
  return ref.watch(orderRepositoryProvider).watchProducts(
        organizationId: organizationId,
        branchId: branchId,
        query: ref.watch(orderSearchProvider),
      );
});

final ordersProvider = StreamProvider<List<OrderSummary>>((ref) {
  final session = ref.watch(sessionControllerProvider);
  final organizationId = session.business?.id;
  if (organizationId == null) return Stream.value(const []);
  return ref.watch(orderRepositoryProvider).watchOrders(
        organizationId: organizationId,
        branchId: session.branch?.id,
      );
});

final orderDetailProvider =
    FutureProvider.family<OrderDetail?, String>((ref, id) {
  final organizationId = ref.watch(sessionControllerProvider).business?.id;
  if (organizationId == null) return Future.value();
  ref.watch(ordersProvider);
  return ref.watch(orderRepositoryProvider).orderDetail(
        organizationId: organizationId,
        orderId: id,
      );
});

@immutable
class OrderCartLine {
  const OrderCartLine({required this.product, required this.quantity});
  final OrderProduct product;
  final int quantity;
  int get totalMinor => quantity * product.priceMinor;
  OrderCartLine copyWith({int? quantity}) =>
      OrderCartLine(product: product, quantity: quantity ?? this.quantity);
}

@immutable
class OrderCartState {
  const OrderCartState({
    required this.idempotencyKey,
    this.lines = const [],
    this.customer,
    this.source = OrderSource.facebook,
  });
  final String idempotencyKey;
  final List<OrderCartLine> lines;
  final CustomerListItem? customer;
  final OrderSource source;
  int get subtotalMinor => lines.fold(0, (sum, line) => sum + line.totalMinor);
  OrderCartState copyWith({
    String? idempotencyKey,
    List<OrderCartLine>? lines,
    CustomerListItem? customer,
    bool clearCustomer = false,
    OrderSource? source,
  }) =>
      OrderCartState(
        idempotencyKey: idempotencyKey ?? this.idempotencyKey,
        lines: lines ?? this.lines,
        customer: clearCustomer ? null : customer ?? this.customer,
        source: source ?? this.source,
      );
}

final orderCartProvider =
    NotifierProvider<OrderCart, OrderCartState>(OrderCart.new);

class OrderCart extends Notifier<OrderCartState> {
  final Uuid _uuid = const Uuid();
  @override
  OrderCartState build() => OrderCartState(idempotencyKey: _uuid.v4());
  void add(OrderProduct product) {
    final lines = [...state.lines];
    final index =
        lines.indexWhere((line) => line.product.variantId == product.variantId);
    if (index < 0) {
      lines.add(OrderCartLine(product: product, quantity: 1));
    } else if (lines[index].quantity < product.quantityOnHand) {
      lines[index] = lines[index].copyWith(quantity: lines[index].quantity + 1);
    }
    state = state.copyWith(lines: lines);
  }

  void quantity(String variantId, int quantity) {
    final lines = [...state.lines];
    final index =
        lines.indexWhere((line) => line.product.variantId == variantId);
    if (index < 0) return;
    if (quantity <= 0) {
      lines.removeAt(index);
    } else if (quantity <= lines[index].product.quantityOnHand) {
      lines[index] = lines[index].copyWith(quantity: quantity);
    }
    state = state.copyWith(lines: lines);
  }

  void customer(CustomerListItem? value) => state = value == null
      ? state.copyWith(clearCustomer: true)
      : state.copyWith(customer: value);
  void source(OrderSource value) => state = state.copyWith(source: value);
  void clear() => state = OrderCartState(idempotencyKey: _uuid.v4());
}

class OrderActions {
  OrderActions(this._ref);
  final Ref _ref;

  Future<Result<String>> create({
    int discountMinor = 0,
    int deliveryFeeMinor = 0,
    String? recipientName,
    String? recipientPhone,
    String? deliveryAddress,
    String? note,
  }) async {
    final session = _ref.read(sessionControllerProvider);
    final organizationId = session.business?.id;
    final branchId = session.branch?.id;
    final userId = session.user?.id;
    if (organizationId == null ||
        branchId == null ||
        userId == null ||
        !session.can(ZxPermission.manageOrders.code)) {
      return const FailureResult(
        PermissionFailure('You are not allowed to create orders.'),
      );
    }
    final branchFailure =
        _ref.read(sessionControllerProvider.notifier).requireBranch(branchId);
    if (branchFailure != null) return FailureResult(branchFailure);
    final cart = _ref.read(orderCartProvider);
    final result = await _ref.read(orderRepositoryProvider).createOrder(
          organizationId: organizationId,
          userId: userId,
          draft: OrderDraft(
            branchId: branchId,
            source: cart.source,
            customerId: cart.customer?.id,
            lines: [
              for (final line in cart.lines)
                OrderLineDraft(
                  variantId: line.product.variantId,
                  quantity: line.quantity,
                  unitPriceMinor: line.product.priceMinor,
                ),
            ],
            discountMinor: discountMinor,
            deliveryFeeMinor: deliveryFeeMinor,
            recipientName: recipientName,
            recipientPhone: recipientPhone,
            deliveryAddress: deliveryAddress,
            note: note,
            idempotencyKey: cart.idempotencyKey,
          ),
        );
    result.fold((_) {}, (_) => _ref.read(orderCartProvider.notifier).clear());
    return result;
  }

  Future<Result<void>> transition(String id, OrderStatus status) async {
    final session = _ref.read(sessionControllerProvider);
    final organizationId = session.business?.id;
    final userId = session.user?.id;
    if (organizationId == null ||
        userId == null ||
        !session.can(ZxPermission.manageOrders.code)) {
      return const FailureResult(
        PermissionFailure('You are not allowed to manage orders.'),
      );
    }
    final deviceId = await _ref.read(deviceIdentityProvider).getOrCreate();
    return _ref.read(orderRepositoryProvider).transition(
          organizationId: organizationId,
          userId: userId,
          deviceId: deviceId,
          orderId: id,
          status: status,
        );
  }

  Future<Result<void>> pay(
    String id,
    int amountMinor,
    String idempotencyKey,
  ) async {
    final session = _ref.read(sessionControllerProvider);
    final organizationId = session.business?.id;
    final userId = session.user?.id;
    if (organizationId == null ||
        userId == null ||
        !session.can(ZxPermission.manageOrders.code)) {
      return const FailureResult(
        PermissionFailure('You are not allowed to record payments.'),
      );
    }
    return _ref.read(orderRepositoryProvider).recordPayment(
          organizationId: organizationId,
          userId: userId,
          orderId: id,
          amountMinor: amountMinor,
          idempotencyKey: idempotencyKey,
        );
  }
}

final orderActionsProvider = Provider(OrderActions.new);
