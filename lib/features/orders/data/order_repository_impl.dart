import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/permissions/branch_access.dart';
import '../../../core/utils/result.dart';
import '../../inventory/domain/entities/inventory_entities.dart';
import '../../inventory/domain/services/stock_rules.dart';
import '../domain/entities/order_entities.dart';
import '../domain/repositories/order_repository.dart';
import '../domain/services/order_rules.dart';

class _OrderRuleException implements Exception {
  const _OrderRuleException(this.message);
  final String message;
}

/// Orders reserve stock when confirmed and release it when cancelled.
/// Completing an order keeps the allocation, so the stock movement history
/// shows `order_allocated` at confirmation and nothing further on completion.
/// Every balance change is a stock_movements row in the same transaction.
class OrderRepositoryImpl implements OrderRepository {
  OrderRepositoryImpl(this._database);

  final AppDatabase _database;
  final Uuid _uuid = const Uuid();

  BranchAccess get _branchAccess => BranchAccess(_database);

  @override
  Stream<List<OrderProduct>> watchProducts({
    required String organizationId,
    required String branchId,
    String query = '',
  }) {
    final select = _database.select(_database.productVariants).join([
      innerJoin(
        _database.products,
        _database.products.id.equalsExp(_database.productVariants.productId),
      ),
      leftOuterJoin(
        _database.inventoryLevels,
        _database.inventoryLevels.productVariantId
                .equalsExp(_database.productVariants.id) &
            _database.inventoryLevels.branchId.equals(branchId),
      ),
    ])
      ..where(
        _database.productVariants.organizationId.equals(organizationId) &
            _database.productVariants.isActive.equals(true) &
            _database.productVariants.deletedAt.isNull() &
            _database.products.isActive.equals(true) &
            _database.products.deletedAt.isNull(),
      )
      ..orderBy([OrderingTerm.asc(_database.products.name)]);
    final needle = query.trim().toLowerCase();
    return select.watch().map((rows) {
      final items = <OrderProduct>[];
      for (final row in rows) {
        final variant = row.readTable(_database.productVariants);
        final product = row.readTable(_database.products);
        final name = variant.name == null || variant.name!.trim().isEmpty
            ? product.name
            : '${product.name} · ${variant.name}';
        if (needle.isNotEmpty &&
            !name.toLowerCase().contains(needle) &&
            !variant.sku.toLowerCase().contains(needle)) continue;
        items.add(
          OrderProduct(
            variantId: variant.id,
            name: name,
            sku: variant.sku,
            priceMinor: variant.sellingPriceMinor,
            quantityOnHand:
                row.readTableOrNull(_database.inventoryLevels)?.quantityOnHand ??
                    0,
          ),
        );
      }
      return items;
    });
  }

  @override
  Stream<List<OrderSummary>> watchOrders({
    required String organizationId,
    String? branchId,
  }) {
    final select = _database.select(_database.orders).join([
      leftOuterJoin(
        _database.customers,
        _database.customers.id.equalsExp(_database.orders.customerId),
      ),
    ])
      ..where(
        _database.orders.organizationId.equals(organizationId) &
            (branchId == null
                ? const Constant(true)
                : _database.orders.branchId.equals(branchId)),
      )
      ..orderBy([OrderingTerm.desc(_database.orders.orderedAt)]);
    return select.watch().map(
          (rows) => [
            for (final row in rows)
              _summary(
                row.readTable(_database.orders),
                row.readTableOrNull(_database.customers)?.name,
              ),
          ],
        );
  }

  @override
  Future<OrderDetail?> orderDetail({
    required String organizationId,
    required String orderId,
  }) async {
    final order = await _orderRow(organizationId, orderId);
    if (order == null) return null;
    final customer = order.customerId == null
        ? null
        : await (_database.select(_database.customers)
              ..where((row) => row.id.equals(order.customerId!)))
            .getSingleOrNull();
    final items = await (_database.select(_database.orderItems)
          ..where((row) => row.orderId.equals(orderId)))
        .get();
    return OrderDetail(
      summary: _summary(order, customer?.name),
      branchId: order.branchId,
      customerId: order.customerId,
      recipientName: order.recipientName,
      recipientPhone: order.recipientPhone,
      deliveryAddress: order.deliveryAddress,
      note: order.note,
      lines: [
        for (final item in items)
          OrderLineDetail(
            id: item.id,
            variantId: item.productVariantId,
            name: item.variantName == null || item.variantName!.trim().isEmpty
                ? item.productName
                : '${item.productName} · ${item.variantName}',
            sku: item.sku,
            quantity: item.quantity,
            unitPriceMinor: item.unitPriceMinor,
            lineTotalMinor: item.lineTotalMinor,
          ),
      ],
    );
  }

  @override
  Future<Result<String>> createOrder({
    required String organizationId,
    required String userId,
    required OrderDraft draft,
  }) async {
    if (draft.lines.isEmpty) {
      return const FailureResult(ValidationFailure('Add at least one item.'));
    }
    if (draft.lines.map((line) => line.variantId).toSet().length !=
        draft.lines.length) {
      return const FailureResult(
        ValidationFailure('A product can appear only once in an order.'),
      );
    }
    try {
      await _branchAccess.require(
        userId: userId,
        organizationId: organizationId,
        branchId: draft.branchId,
        action: 'record orders in this branch',
      );
      final existing = await (_database.select(_database.orders)
            ..where((row) => row.idempotencyKey.equals(draft.idempotencyKey)))
          .getSingleOrNull();
      if (existing != null) return Success(existing.id);

      final organization = await (_database.select(_database.organizations)
            ..where((row) => row.id.equals(organizationId)))
          .getSingle();
      if (draft.customerId != null) {
        final customer = await (_database.select(_database.customers)
              ..where(
                (row) =>
                    row.id.equals(draft.customerId!) &
                    row.organizationId.equals(organizationId) &
                    row.deletedAt.isNull(),
              ))
            .getSingleOrNull();
        if (customer == null) throw const _OrderRuleException('Customer not found.');
      }

      final checked = <(ProductVariantRow, ProductRow, OrderLineDraft)>[];
      for (final line in draft.lines) {
        final variant = await (_database.select(_database.productVariants)
              ..where(
                (row) =>
                    row.id.equals(line.variantId) &
                    row.organizationId.equals(organizationId) &
                    row.deletedAt.isNull(),
              ))
            .getSingleOrNull();
        if (variant == null) throw const _OrderRuleException('Product not found.');
        final product = await (_database.select(_database.products)
              ..where((row) => row.id.equals(variant.productId)))
            .getSingle();
        checked.add((variant, product, line));
      }

      final subtotal = OrderRules.subtotal(draft.lines);
      final total = OrderRules.total(
        subtotalMinor: subtotal,
        discountMinor: draft.discountMinor,
        deliveryFeeMinor: draft.deliveryFeeMinor,
      );
      final now = DateTime.now();
      final orderId = _uuid.v4();
      final orderNumber = _documentNumber('ORD', now, orderId);

      await _database.transaction(() async {
        await _branchAccess.require(
          userId: userId,
          organizationId: organizationId,
          branchId: draft.branchId,
          action: 'record orders in this branch',
        );
        final duplicate = await (_database.select(_database.orders)
              ..where((row) => row.idempotencyKey.equals(draft.idempotencyKey)))
            .getSingleOrNull();
        if (duplicate != null) return;
        await _database.into(_database.orders).insert(
              OrdersCompanion.insert(
                id: orderId,
                organizationId: organizationId,
                branchId: draft.branchId,
                orderNumber: orderNumber,
                customerId: Value(draft.customerId),
                source: Value(draft.source.code),
                currencyCode: Value(organization.currencyCode),
                subtotalMinor: subtotal,
                discountMinor: Value(draft.discountMinor),
                deliveryFeeMinor: Value(draft.deliveryFeeMinor),
                totalMinor: total,
                recipientName: Value(_clean(draft.recipientName)),
                recipientPhone: Value(_clean(draft.recipientPhone)),
                deliveryAddress: Value(_clean(draft.deliveryAddress)),
                note: Value(_clean(draft.note)),
                idempotencyKey: draft.idempotencyKey,
                createdBy: userId,
                orderedAt: Value(now),
                createdAt: Value(now),
                updatedAt: Value(now),
              ),
            );
        for (final (variant, product, line) in checked) {
          await _database.into(_database.orderItems).insert(
                OrderItemsCompanion.insert(
                  id: _uuid.v4(),
                  orderId: orderId,
                  productVariantId: variant.id,
                  productName: product.name,
                  variantName: Value(variant.name),
                  sku: variant.sku,
                  quantity: line.quantity,
                  unitPriceMinor: line.unitPriceMinor,
                  lineTotalMinor: line.quantity * line.unitPriceMinor,
                ),
              );
        }
      });
      final created = await (_database.select(_database.orders)
            ..where((row) => row.idempotencyKey.equals(draft.idempotencyKey)))
          .getSingle();
      return Success(created.id);
    } on BranchAccessException catch (error) {
      return FailureResult(error.toFailure());
    } on _OrderRuleException catch (error) {
      return FailureResult(ValidationFailure(error.message));
    } on ArgumentError catch (error) {
      return FailureResult(ValidationFailure('${error.message}'));
    } catch (error, stack) {
      AppLogger.error('Order creation failed', error: error, stackTrace: stack);
      return const FailureResult(DatabaseFailure('Could not create the order.'));
    }
  }

  @override
  Future<Result<void>> transition({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String orderId,
    required OrderStatus status,
  }) async {
    try {
      await _database.transaction(() async {
        final order = await _orderRow(organizationId, orderId);
        if (order == null) throw const _OrderRuleException('Order not found.');
        await _branchAccess.require(
          userId: userId,
          organizationId: organizationId,
          branchId: order.branchId,
          action: 'manage orders in this branch',
        );
        final current = OrderStatus.fromCode(order.status);
        if (!OrderRules.canTransition(current, status)) {
          throw _OrderRuleException(
            'Cannot move an order from ${current.label} to ${status.label}.',
          );
        }
        final now = DateTime.now();
        final items = await (_database.select(_database.orderItems)
              ..where((row) => row.orderId.equals(orderId)))
            .get();

        if (status == OrderStatus.confirmed) {
          for (final item in items) {
            await _applyMovement(
              organizationId: organizationId,
              branchId: order.branchId,
              variantId: item.productVariantId,
              delta: -item.quantity,
              type: StockMovementType.orderAllocated,
              orderId: orderId,
              userId: userId,
              deviceId: deviceId,
              displayName: item.productName,
              idempotencyKey: 'order:$orderId:allocate:${item.id}',
            );
          }
        }
        if (status == OrderStatus.cancelled && current != OrderStatus.draft) {
          for (final item in items) {
            await _applyMovement(
              organizationId: organizationId,
              branchId: order.branchId,
              variantId: item.productVariantId,
              delta: item.quantity,
              type: StockMovementType.orderReleased,
              orderId: orderId,
              userId: userId,
              deviceId: deviceId,
              displayName: item.productName,
              idempotencyKey: 'order:$orderId:release:${item.id}',
            );
          }
        }
        await (_database.update(_database.orders)
              ..where((row) => row.id.equals(orderId)))
            .write(
          OrdersCompanion(
            status: Value(status.code),
            updatedAt: Value(now),
            completedAt: Value(status == OrderStatus.completed ? now : null),
            cancelledAt: Value(status == OrderStatus.cancelled ? now : null),
            version: Value(order.version + 1),
          ),
        );
      });
      return const Success(null);
    } on BranchAccessException catch (error) {
      return FailureResult(error.toFailure());
    } on _OrderRuleException catch (error) {
      return FailureResult(ValidationFailure(error.message));
    } on StateError catch (error) {
      return FailureResult(ValidationFailure(error.message));
    } catch (error, stack) {
      AppLogger.error('Order transition failed', error: error, stackTrace: stack);
      return const FailureResult(DatabaseFailure('Could not update the order.'));
    }
  }

  @override
  Future<Result<void>> recordPayment({
    required String organizationId,
    required String userId,
    required String orderId,
    required int amountMinor,
  }) async {
    if (amountMinor <= 0) {
      return const FailureResult(ValidationFailure('Amount must be positive.'));
    }
    try {
      await _database.transaction(() async {
        final order = await _orderRow(organizationId, orderId);
        if (order == null) throw const _OrderRuleException('Order not found.');
        await _branchAccess.require(
          userId: userId,
          organizationId: organizationId,
          branchId: order.branchId,
          action: 'manage orders in this branch',
        );
        if (order.status == OrderStatus.cancelled.code) {
          throw const _OrderRuleException('Cancelled orders cannot be paid.');
        }
        final paid = order.amountPaidMinor + amountMinor;
        if (paid > order.totalMinor) {
          throw const _OrderRuleException('Payment exceeds the order balance.');
        }
        final now = DateTime.now();
        await (_database.update(_database.orders)
              ..where((row) => row.id.equals(orderId)))
            .write(
          OrdersCompanion(
            amountPaidMinor: Value(paid),
            paymentStatus: Value(paid >= order.totalMinor ? 'paid' : 'partial'),
            updatedAt: Value(now),
            version: Value(order.version + 1),
          ),
        );
        if (order.customerId != null) {
          final previous = await (_database.select(_database.customerTransactions)
                ..where((row) => row.customerId.equals(order.customerId!))
                ..orderBy([(row) => OrderingTerm.desc(row.createdAt)])
                ..limit(1))
              .getSingleOrNull();
          final balanceAfter = (previous?.balanceAfterMinor ?? 0) - amountMinor;
          await _database.into(_database.customerTransactions).insert(
                CustomerTransactionsCompanion.insert(
                  id: _uuid.v4(),
                  organizationId: organizationId,
                  customerId: order.customerId!,
                  transactionType: 'order_payment',
                  referenceType: const Value('order'),
                  referenceId: Value(orderId),
                  amountMinor: -amountMinor,
                  balanceAfterMinor: balanceAfter,
                  note: Value('Payment for ${order.orderNumber}'),
                  createdBy: Value(userId),
                  createdAt: Value(now),
                ),
              );
        }
      });
      return const Success(null);
    } on BranchAccessException catch (error) {
      return FailureResult(error.toFailure());
    } on _OrderRuleException catch (error) {
      return FailureResult(ValidationFailure(error.message));
    } catch (error, stack) {
      AppLogger.error('Order payment failed', error: error, stackTrace: stack);
      return const FailureResult(DatabaseFailure('Could not record the payment.'));
    }
  }

  Future<void> _applyMovement({
    required String organizationId,
    required String branchId,
    required String variantId,
    required int delta,
    required StockMovementType type,
    required String orderId,
    required String userId,
    required String deviceId,
    required String displayName,
    required String idempotencyKey,
  }) async {
    final duplicate = await (_database.select(_database.stockMovements)
          ..where((row) => row.idempotencyKey.equals(idempotencyKey)))
        .getSingleOrNull();
    if (duplicate != null) return;
    final level = await (_database.select(_database.inventoryLevels)
          ..where(
            (row) =>
                row.branchId.equals(branchId) &
                row.productVariantId.equals(variantId),
          ))
        .getSingleOrNull();
    final current = level?.quantityOnHand ?? 0;
    if (delta < 0 && current < -delta) {
      throw _OrderRuleException(
        'Insufficient stock for $displayName. Available: $current.',
      );
    }
    final next = StockRules.quantityAfter(
      currentQuantity: current,
      quantityDelta: delta,
    );
    final now = DateTime.now();
    if (level == null) {
      await _database.into(_database.inventoryLevels).insert(
            InventoryLevelsCompanion.insert(
              id: _uuid.v4(),
              organizationId: organizationId,
              branchId: branchId,
              productVariantId: variantId,
              quantityOnHand: Value(next),
            ),
          );
    } else {
      await (_database.update(_database.inventoryLevels)
            ..where((row) => row.id.equals(level.id)))
          .write(
        InventoryLevelsCompanion(
          quantityOnHand: Value(next),
          updatedAt: Value(now),
          version: Value(level.version + 1),
        ),
      );
    }
    await _database.into(_database.stockMovements).insert(
          StockMovementsCompanion.insert(
            id: _uuid.v4(),
            organizationId: organizationId,
            branchId: branchId,
            productVariantId: variantId,
            movementType: type.code,
            quantityDelta: delta,
            quantityAfter: next,
            referenceType: const Value('order'),
            referenceId: Value(orderId),
            createdBy: Value(userId),
            deviceId: Value(deviceId),
            idempotencyKey: Value(idempotencyKey),
            createdAt: Value(now),
          ),
        );
  }

  Future<OrderRow?> _orderRow(String organizationId, String orderId) =>
      (_database.select(_database.orders)
            ..where(
              (row) =>
                  row.id.equals(orderId) &
                  row.organizationId.equals(organizationId),
            ))
          .getSingleOrNull();

  OrderSummary _summary(OrderRow row, String? customerName) => OrderSummary(
        id: row.id,
        orderNumber: row.orderNumber,
        status: row.status,
        paymentStatus: row.paymentStatus,
        source: row.source,
        customerName: customerName ?? row.recipientName,
        totalMinor: row.totalMinor,
        amountPaidMinor: row.amountPaidMinor,
        orderedAt: row.orderedAt,
      );

  String _documentNumber(String prefix, DateTime now, String id) {
    final date = '${now.year}${now.month.toString().padLeft(2, '0')}'
        '${now.day.toString().padLeft(2, '0')}';
    return '$prefix-$date-${id.substring(0, 6).toUpperCase()}';
  }

  String? _clean(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }
}
