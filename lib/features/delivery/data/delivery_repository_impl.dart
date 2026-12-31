import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/permissions/branch_access.dart';
import '../../../core/utils/result.dart';
import '../domain/entities/delivery_entities.dart';
import '../domain/repositories/delivery_repository.dart';
import '../domain/services/delivery_rules.dart';

class _DeliveryRuleException implements Exception {
  const _DeliveryRuleException(this.message);
  final String message;
}

/// A delivery belongs to exactly one order and copies its items, so the
/// delivery note is a snapshot that later order edits cannot rewrite.
class DeliveryRepositoryImpl implements DeliveryRepository {
  DeliveryRepositoryImpl(this._database);

  final AppDatabase _database;
  final Uuid _uuid = const Uuid();

  BranchAccess get _branchAccess => BranchAccess(_database);

  @override
  Stream<List<DeliverySummary>> watchDeliveries({
    required String organizationId,
    String? branchId,
  }) {
    final select = _database.select(_database.deliveries).join([
      innerJoin(
        _database.orders,
        _database.orders.id.equalsExp(_database.deliveries.orderId),
      ),
    ])
      ..where(
        _database.deliveries.organizationId.equals(organizationId) &
            (branchId == null
                ? const Constant(true)
                : _database.deliveries.branchId.equals(branchId)),
      )
      ..orderBy([OrderingTerm.desc(_database.deliveries.createdAt)]);
    return select.watch().map(
          (rows) => [
            for (final row in rows)
              _summary(
                row.readTable(_database.deliveries),
                row.readTable(_database.orders).orderNumber,
              ),
          ],
        );
  }

  @override
  Future<DeliveryNote?> deliveryNote({
    required String organizationId,
    required String deliveryId,
  }) async {
    final delivery = await (_database.select(_database.deliveries)
          ..where(
            (row) =>
                row.id.equals(deliveryId) &
                row.organizationId.equals(organizationId),
          ))
        .getSingleOrNull();
    if (delivery == null) return null;
    final order = await (_database.select(_database.orders)
          ..where((row) => row.id.equals(delivery.orderId)))
        .getSingle();
    final organization = await (_database.select(_database.organizations)
          ..where((row) => row.id.equals(organizationId)))
        .getSingle();
    final branch = await (_database.select(_database.branches)
          ..where((row) => row.id.equals(delivery.branchId)))
        .getSingle();
    final items = await (_database.select(_database.deliveryItems)
          ..where((row) => row.deliveryId.equals(deliveryId)))
        .get();
    return DeliveryNote(
      summary: _summary(delivery, order.orderNumber),
      businessName: organization.name,
      branchName: branch.name,
      orderTotalMinor: order.totalMinor,
      balanceDueMinor: order.totalMinor - order.amountPaidMinor,
      lines: [
        for (final item in items)
          DeliveryLine(
            name: item.variantName == null || item.variantName!.trim().isEmpty
                ? item.productName
                : '${item.productName} · ${item.variantName}',
            sku: item.sku,
            quantity: item.quantity,
          ),
      ],
    );
  }

  @override
  Future<Result<String>> createDelivery({
    required String organizationId,
    required String userId,
    required DeliveryDraft draft,
  }) async {
    if (draft.recipientName.trim().isEmpty ||
        draft.recipientPhone.trim().isEmpty ||
        draft.deliveryAddress.trim().isEmpty) {
      return const FailureResult(
        ValidationFailure('Recipient name, phone and address are required.'),
      );
    }
    if (draft.feeMinor < 0) {
      return const FailureResult(ValidationFailure('Delivery fee is invalid.'));
    }
    try {
      final order = await (_database.select(_database.orders)
            ..where(
              (row) =>
                  row.id.equals(draft.orderId) &
                  row.organizationId.equals(organizationId),
            ))
          .getSingleOrNull();
      if (order == null) {
        return const FailureResult(NotFoundFailure('Order not found.'));
      }
      if (order.status == 'cancelled') {
        return const FailureResult(
          ValidationFailure('A cancelled order cannot be delivered.'),
        );
      }
      if (order.status == 'draft') {
        return const FailureResult(
          ValidationFailure('Confirm the order before creating a delivery.'),
        );
      }
      // The branch comes from the stored order, never from the caller.
      await _branchAccess.require(
        userId: userId,
        organizationId: organizationId,
        branchId: order.branchId,
        action: 'manage deliveries in this branch',
      );
      final existing = await (_database.select(_database.deliveries)
            ..where((row) => row.orderId.equals(draft.orderId)))
          .getSingleOrNull();
      if (existing != null) return Success(existing.id);

      final items = await (_database.select(_database.orderItems)
            ..where((row) => row.orderId.equals(draft.orderId)))
          .get();
      if (items.isEmpty) {
        return const FailureResult(
          ValidationFailure('The order has no items.'),
        );
      }
      final now = DateTime.now();
      final deliveryId = _uuid.v4();
      await _database.transaction(() async {
        await _branchAccess.require(
          userId: userId,
          organizationId: organizationId,
          branchId: order.branchId,
          action: 'manage deliveries in this branch',
        );
        final duplicate = await (_database.select(_database.deliveries)
              ..where((row) => row.orderId.equals(draft.orderId)))
            .getSingleOrNull();
        if (duplicate != null) return;
        await _database.into(_database.deliveries).insert(
              DeliveriesCompanion.insert(
                id: deliveryId,
                organizationId: organizationId,
                branchId: order.branchId,
                orderId: draft.orderId,
                deliveryNumber: _documentNumber('DLV', now, deliveryId),
                recipientName: draft.recipientName.trim(),
                recipientPhone: draft.recipientPhone.trim(),
                deliveryAddress: draft.deliveryAddress.trim(),
                courierName: Value(_clean(draft.courierName)),
                trackingReference: Value(_clean(draft.trackingReference)),
                feeMinor: Value(draft.feeMinor),
                note: Value(_clean(draft.note)),
                scheduledAt: Value(draft.scheduledAt),
                createdBy: userId,
                createdAt: Value(now),
                updatedAt: Value(now),
              ),
            );
        for (final item in items) {
          await _database.into(_database.deliveryItems).insert(
                DeliveryItemsCompanion.insert(
                  id: _uuid.v4(),
                  deliveryId: deliveryId,
                  orderItemId: item.id,
                  productName: item.productName,
                  variantName: Value(item.variantName),
                  sku: item.sku,
                  quantity: item.quantity,
                ),
              );
        }
      });
      final created = await (_database.select(_database.deliveries)
            ..where((row) => row.orderId.equals(draft.orderId)))
          .getSingle();
      return Success(created.id);
    } on BranchAccessException catch (error) {
      return FailureResult(error.toFailure());
    } on _DeliveryRuleException catch (error) {
      return FailureResult(ValidationFailure(error.message));
    } catch (error, stack) {
      AppLogger.error(
        'Delivery creation failed',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(
        DatabaseFailure('Could not create the delivery.'),
      );
    }
  }

  @override
  Future<Result<void>> setStatus({
    required String organizationId,
    required String userId,
    required String deliveryId,
    required DeliveryStatus status,
  }) async {
    try {
      await _database.transaction(() async {
        final delivery = await (_database.select(_database.deliveries)
              ..where(
                (row) =>
                    row.id.equals(deliveryId) &
                    row.organizationId.equals(organizationId),
              ))
            .getSingleOrNull();
        if (delivery == null) {
          throw const _DeliveryRuleException('Delivery not found.');
        }
        await _branchAccess.require(
          userId: userId,
          organizationId: organizationId,
          branchId: delivery.branchId,
          action: 'manage deliveries in this branch',
        );
        final current = DeliveryStatus.fromCode(delivery.status);
        if (!DeliveryRules.canTransition(current, status)) {
          throw _DeliveryRuleException(
            'Cannot move a delivery from ${current.label} to ${status.label}.',
          );
        }
        final now = DateTime.now();
        await (_database.update(_database.deliveries)
              ..where((row) => row.id.equals(deliveryId)))
            .write(
          DeliveriesCompanion(
            status: Value(status.code),
            deliveredAt: Value(status == DeliveryStatus.delivered ? now : null),
            updatedAt: Value(now),
            version: Value(delivery.version + 1),
          ),
        );
      });
      return const Success(null);
    } on BranchAccessException catch (error) {
      return FailureResult(error.toFailure());
    } on _DeliveryRuleException catch (error) {
      return FailureResult(ValidationFailure(error.message));
    } catch (error, stack) {
      AppLogger.error(
        'Delivery update failed',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(
        DatabaseFailure('Could not update the delivery.'),
      );
    }
  }

  DeliverySummary _summary(DeliveryRow row, String orderNumber) =>
      DeliverySummary(
        id: row.id,
        deliveryNumber: row.deliveryNumber,
        orderId: row.orderId,
        orderNumber: orderNumber,
        status: row.status,
        recipientName: row.recipientName,
        recipientPhone: row.recipientPhone,
        deliveryAddress: row.deliveryAddress,
        courierName: row.courierName,
        trackingReference: row.trackingReference,
        feeMinor: row.feeMinor,
        createdAt: row.createdAt,
        scheduledAt: row.scheduledAt,
        deliveredAt: row.deliveredAt,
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
