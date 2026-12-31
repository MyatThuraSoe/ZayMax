import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/audit/audit_event_writer.dart';
import '../../../core/database/app_database.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/permissions/branch_access.dart';
import '../../../core/permissions/permission_check.dart';
import '../../../core/permissions/permissions.dart';
import '../../../core/sync/data/device_identity.dart';
import '../../../core/sync/data/sync_outbox_repository_impl.dart';
import '../../../core/sync/data/sync_outbox_writer.dart';
import '../../../core/sync/domain/sync_entities.dart';
import '../../../core/utils/result.dart';
import '../../shifts/domain/services/shift_attribution.dart';
import '../domain/entities/customer_entities.dart';
import '../domain/repositories/customer_repository.dart';

class CustomerRepositoryImpl implements CustomerRepository {
  CustomerRepositoryImpl(this._database);

  final AppDatabase _database;
  final Uuid _uuid = const Uuid();

  PermissionCheck get _permissions => PermissionCheck(_database);
  BranchAccess get _branchAccess => BranchAccess(_database);

  /// One query for the whole list. `readsFrom` includes orders and the
  /// ledger, so the list refreshes when an order or payment changes.
  @override
  Stream<List<CustomerListItem>> watchCustomers({
    required String organizationId,
    String query = '',
  }) {
    final needle = query.trim().toLowerCase();
    return _database
        .customSelect(
          'SELECT c.id, c.name, c.phone, c.email, c.is_active, '
          '(SELECT COUNT(*) FROM orders o '
          ' WHERE o.organization_id = c.organization_id '
          ' AND o.customer_id = c.id) AS order_count, '
          '(SELECT COALESCE(SUM(t.amount_minor), 0) '
          ' FROM customer_transactions t '
          ' WHERE t.organization_id = c.organization_id '
          ' AND t.customer_id = c.id) AS balance_minor '
          'FROM customers c '
          'WHERE c.organization_id = ? AND c.deleted_at IS NULL '
          'ORDER BY c.name COLLATE NOCASE',
          variables: [Variable.withString(organizationId)],
          readsFrom: {
            _database.customers,
            _database.orders,
            _database.customerTransactions,
          },
        )
        .watch()
        .map((rows) {
          final result = <CustomerListItem>[];
          for (final row in rows) {
            final name = row.read<String>('name');
            final phone = row.read<String?>('phone');
            final email = row.read<String?>('email');
            if (needle.isNotEmpty &&
                !name.toLowerCase().contains(needle) &&
                !(phone ?? '').toLowerCase().contains(needle) &&
                !(email ?? '').toLowerCase().contains(needle)) {
              continue;
            }
            result.add(
              CustomerListItem(
                id: row.read<String>('id'),
                name: name,
                phone: phone,
                email: email,
                isActive: row.read<bool>('is_active'),
                orderCount: row.read<int>('order_count'),
                balanceMinor: row.read<int>('balance_minor'),
              ),
            );
          }
          return result;
        });
  }

  @override
  Future<CustomerDetail?> customerDetail({
    required String organizationId,
    required String customerId,
  }) async {
    final row = await (_database.select(_database.customers)
          ..where(
            (customer) =>
                customer.id.equals(customerId) &
                customer.organizationId.equals(organizationId) &
                customer.deletedAt.isNull(),
          ))
        .getSingleOrNull();
    if (row == null) return null;
    final balanceExpression = _database.customerTransactions.amountMinor.sum();
    final balanceRow =
        await (_database.selectOnly(_database.customerTransactions)
              ..addColumns([balanceExpression])
              ..where(
                _database.customerTransactions.organizationId
                        .equals(organizationId) &
                    _database.customerTransactions.customerId
                        .equals(customerId),
              ))
            .getSingle();
    return CustomerDetail(
      id: row.id,
      name: row.name,
      phone: row.phone,
      email: row.email,
      address: row.address,
      isActive: row.isActive,
      createdAt: row.createdAt,
      balanceMinor: balanceRow.read(balanceExpression) ?? 0,
      creditLimitMinor: row.creditLimitMinor,
    );
  }

  @override
  Stream<List<CustomerActivity>> watchActivity({
    required String organizationId,
    required String customerId,
  }) {
    final transactionQuery = _database.select(_database.customerTransactions)
      ..where(
        (row) =>
            row.organizationId.equals(organizationId) &
            row.customerId.equals(customerId),
      );
    final orderQuery = _database.select(_database.orders)
      ..where(
        (row) =>
            row.organizationId.equals(organizationId) &
            row.customerId.equals(customerId),
      );
    // Every order status change that matters to the customer (confirm,
    // cancel, payment) writes a ledger row, so watching the ledger also
    // refreshes the order lines below.
    return transactionQuery.watch().asyncMap((transactions) async {
      final orders = await orderQuery.get();
      final rows = <CustomerActivity>[
        for (final entry in transactions)
          CustomerActivity(
            id: entry.id,
            type: entry.transactionType,
            label: entry.note ?? entry.transactionType,
            amountMinor: entry.amountMinor,
            occurredAt: entry.createdAt,
            referenceId: entry.referenceId,
          ),
        for (final order in orders)
          CustomerActivity(
            id: order.id,
            type: 'order',
            label: 'Order ${order.orderNumber} · ${order.status}',
            amountMinor: order.totalMinor,
            occurredAt: order.orderedAt,
            referenceId: order.id,
          ),
      ]..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
      return rows;
    });
  }

  @override
  Future<Result<String>> saveCustomer({
    required String organizationId,
    required String userId,
    required CustomerDraft draft,
    String? customerId,
  }) async {
    try {
      final name = draft.name.trim();
      if (name.isEmpty) {
        return const FailureResult(
          ValidationFailure('Customer name is required.'),
        );
      }
      if (draft.creditLimitMinor < 0) {
        return const FailureResult(
          ValidationFailure('Credit limit cannot be negative.'),
        );
      }
      final allowed = await _permissions.has(
        userId: userId,
        organizationId: organizationId,
        permissionCode: ZxPermission.manageCustomers.code,
      );
      if (!allowed) {
        return const FailureResult(
          PermissionFailure('You do not have permission to manage customers.'),
        );
      }
      final id = customerId ?? _uuid.v4();
      if (customerId == null) {
        await _database.into(_database.customers).insert(
              CustomersCompanion.insert(
                id: id,
                organizationId: organizationId,
                name: name,
                phone: Value(_clean(draft.phone)),
                email: Value(_clean(draft.email)),
                address: Value(_clean(draft.address)),
                creditLimitMinor: Value(draft.creditLimitMinor),
              ),
            );
      } else {
        final current = await _database.transaction(() async {
          final existing = await (_database.select(_database.customers)
                ..where(
                  (row) =>
                      row.id.equals(customerId) &
                      row.organizationId.equals(organizationId) &
                      row.deletedAt.isNull(),
                ))
              .getSingleOrNull();
          if (existing == null) return null;
          final now = DateTime.now();
          await (_database.update(_database.customers)
                ..where((row) => row.id.equals(customerId)))
              .write(
            CustomersCompanion(
              name: Value(name),
              phone: Value(_clean(draft.phone)),
              email: Value(_clean(draft.email)),
              address: Value(_clean(draft.address)),
              creditLimitMinor: Value(draft.creditLimitMinor),
              updatedAt: Value(now),
              version: Value(existing.version + 1),
            ),
          );
          if (existing.creditLimitMinor != draft.creditLimitMinor) {
            await AuditEventWriter(_database).record(
              organizationId: organizationId,
              branchId: null,
              actorUserId: userId,
              action: 'customer.credit_limit.updated',
              entityType: 'customer',
              entityId: customerId,
              occurredAt: now,
              details: {
                'old_limit_minor': existing.creditLimitMinor,
                'new_limit_minor': draft.creditLimitMinor,
              },
            );
          }
          return existing;
        });
        if (current == null) {
          return const FailureResult(NotFoundFailure('Customer not found.'));
        }
      }
      return Success(id);
    } catch (error, stack) {
      AppLogger.error(
        'Could not save customer.',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(DatabaseFailure('Could not save customer.'));
    }
  }

  @override
  Future<Result<void>> recordPayment({
    required String organizationId,
    required String userId,
    required String customerId,
    required CustomerPaymentDraft payment,
  }) async {
    try {
      if (payment.amountMinor <= 0) {
        return const FailureResult(
          ValidationFailure('Payment must be greater than zero.'),
        );
      }
      if (payment.idempotencyKey.trim().isEmpty) {
        return const FailureResult(
          ValidationFailure('Payment operation identifier is missing.'),
        );
      }
      const methods = {
        'cash',
        'card',
        'kbzpay',
        'wavepay',
        'ayapay',
        'mobile_wallet',
        'bank_transfer',
      };
      if (!methods.contains(payment.paymentMethod)) {
        return const FailureResult(
          ValidationFailure('Choose a supported payment method.'),
        );
      }
      final allowed = await _permissions.has(
        userId: userId,
        organizationId: organizationId,
        permissionCode: ZxPermission.processSales.code,
      );
      if (!allowed) {
        return const FailureResult(
          PermissionFailure('You do not have permission to record payments.'),
        );
      }
      await _database.transaction(() async {
        await _branchAccess.require(
          userId: userId,
          organizationId: organizationId,
          branchId: payment.branchId,
          action: 'record a payment in this branch',
        );
        final duplicate =
            await (_database.select(_database.financialTransactions)
                  ..where(
                    (row) => row.idempotencyKey.equals(payment.idempotencyKey),
                  ))
                .getSingleOrNull();
        if (duplicate != null) return;
        final customer = await (_database.select(_database.customers)
              ..where(
                (row) =>
                    row.id.equals(customerId) &
                    row.organizationId.equals(organizationId) &
                    row.isActive.equals(true) &
                    row.deletedAt.isNull(),
              ))
            .getSingleOrNull();
        if (customer == null) {
          throw const _CustomerRuleException('Customer not found or inactive.');
        }
        final balanceExpression =
            _database.customerTransactions.amountMinor.sum();
        final balanceRow =
            await (_database.selectOnly(_database.customerTransactions)
                  ..addColumns([balanceExpression])
                  ..where(
                    _database.customerTransactions.organizationId
                            .equals(organizationId) &
                        _database.customerTransactions.customerId
                            .equals(customerId),
                  ))
                .getSingle();
        final balance = balanceRow.read(balanceExpression) ?? 0;
        if (balance <= 0) {
          throw const _CustomerRuleException(
            'This customer has no outstanding balance.',
          );
        }
        if (payment.amountMinor > balance) {
          throw const _CustomerRuleException(
            'Payment exceeds the outstanding balance.',
          );
        }
        final now = DateTime.now();
        final balanceAfter = balance - payment.amountMinor;
        final shiftId = await ShiftAttribution(_database).openShiftIdFor(
          organizationId: organizationId,
          branchId: payment.branchId,
          userId: userId,
          at: now,
        );
        await _database.requireAccountingPeriodOpen(
          organizationId: organizationId,
          occurredAt: now,
        );
        await _database.into(_database.customerTransactions).insert(
              CustomerTransactionsCompanion.insert(
                id: _uuid.v4(),
                organizationId: organizationId,
                customerId: customerId,
                transactionType: 'customer_payment',
                referenceType: const Value('customer'),
                referenceId: Value(customerId),
                amountMinor: -payment.amountMinor,
                balanceAfterMinor: balanceAfter,
                note: Value(
                  _clean(payment.reference) == null
                      ? 'Customer balance payment'
                      : 'Customer balance payment · ${_clean(payment.reference)}',
                ),
                createdBy: Value(userId),
                shiftId: Value(shiftId),
                createdAt: Value(now),
              ),
            );
        await _database.into(_database.financialTransactions).insert(
              FinancialTransactionsCompanion.insert(
                id: _uuid.v4(),
                organizationId: organizationId,
                branchId: Value(payment.branchId),
                transactionType: 'customer_payment',
                referenceType: const Value('customer'),
                referenceId: Value(customerId),
                amountMinor: payment.amountMinor,
                paymentMethod: Value(payment.paymentMethod),
                note: Value(_clean(payment.reference)),
                idempotencyKey: payment.idempotencyKey,
                createdBy: Value(userId),
                shiftId: Value(shiftId),
                occurredAt: now,
              ),
            );
        await AuditEventWriter(_database).record(
          organizationId: organizationId,
          branchId: payment.branchId,
          actorUserId: userId,
          action: 'customer.settlement.recorded',
          entityType: 'customer',
          entityId: customerId,
          referenceType: 'customer',
          referenceId: customerId,
          occurredAt: now,
          details: {
            'amount_minor': payment.amountMinor,
            'balance_after_minor': balanceAfter,
          },
        );
      });
      return const Success(null);
    } on BranchAccessException catch (error) {
      return FailureResult(error.toFailure());
    } on _CustomerRuleException catch (error) {
      return FailureResult(ValidationFailure(error.message));
    } on StateError catch (error) {
      return FailureResult(ValidationFailure(error.message));
    } catch (error, stack) {
      AppLogger.error(
        'Could not record customer payment.',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(DatabaseFailure('Could not record payment.'));
    }
  }

  @override
  Future<Result<void>> setActive({
    required String organizationId,
    required String userId,
    required String customerId,
    required bool isActive,
  }) async {
    try {
      final allowed = await _permissions.has(
        userId: userId,
        organizationId: organizationId,
        permissionCode: ZxPermission.manageCustomers.code,
      );
      if (!allowed) {
        return const FailureResult(
          PermissionFailure('You do not have permission to manage customers.'),
        );
      }
      final current = await customerDetail(
        organizationId: organizationId,
        customerId: customerId,
      );
      if (current == null) {
        return const FailureResult(NotFoundFailure('Customer not found.'));
      }
      await (_database.update(_database.customers)
            ..where((row) => row.id.equals(customerId)))
          .write(
        CustomersCompanion(
          isActive: Value(isActive),
          updatedAt: Value(DateTime.now()),
        ),
      );
      return const Success(null);
    } catch (error, stack) {
      AppLogger.error(
        'Could not update customer.',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(DatabaseFailure('Could not update customer.'));
    }
  }

  @override
  Future<Result<void>> deleteCustomer({
    required String organizationId,
    required String userId,
    required String customerId,
  }) =>
      _setCustomerDeleted(
        organizationId: organizationId,
        userId: userId,
        customerId: customerId,
        deleted: true,
      );

  @override
  Future<Result<void>> restoreCustomer({
    required String organizationId,
    required String userId,
    required String customerId,
  }) =>
      _setCustomerDeleted(
        organizationId: organizationId,
        userId: userId,
        customerId: customerId,
        deleted: false,
      );

  Future<Result<void>> _setCustomerDeleted({
    required String organizationId,
    required String userId,
    required String customerId,
    required bool deleted,
  }) async {
    try {
      final allowed = await _permissions.has(
        userId: userId,
        organizationId: organizationId,
        permissionCode: ZxPermission.manageCustomers.code,
      );
      if (!allowed) {
        return const FailureResult(
          PermissionFailure('You do not have permission to manage customers.'),
        );
      }
      final deviceId = await DeviceIdentityService(_database).getOrCreate();
      final now = DateTime.now();
      final changed = await _database.transaction<bool>(() async {
        final current = await (_database.select(_database.customers)
              ..where(
                (row) =>
                    row.id.equals(customerId) &
                    row.organizationId.equals(organizationId),
              ))
            .getSingleOrNull();
        if (current == null) return false;
        await (_database.update(_database.customers)
              ..where((row) => row.id.equals(customerId)))
            .write(
          CustomersCompanion(
            deletedAt: Value(deleted ? now : null),
            isActive: Value(deleted ? false : true),
            updatedAt: Value(now),
            version: Value(current.version + 1),
          ),
        );
        await AuditEventWriter(_database).record(
          organizationId: organizationId,
          branchId: null,
          actorUserId: userId,
          action: deleted ? 'CUSTOMER_DELETED' : 'CUSTOMER_RESTORED',
          entityType: 'customer',
          entityId: customerId,
          occurredAt: now,
          details: {'deleted': deleted},
        );
        await SyncOutboxWriter(SyncOutboxRepositoryImpl(_database)).enqueue(
          organizationId: organizationId,
          entityType: 'customer',
          entityId: customerId,
          operation: deleted ? SyncOperation.delete : SyncOperation.upsert,
          payload: {
            'id': customerId,
            'deleted': deleted,
            'updated_at': now.toIso8601String(),
          },
          baseVersion: current.version,
          localVersion: current.version + 1,
          deviceId: deviceId,
          userId: userId,
        );
        return true;
      });
      if (!changed) {
        return const FailureResult(NotFoundFailure('Customer not found.'));
      }
      return const Success(null);
    } catch (error, stack) {
      AppLogger.error(
        'Could not change customer deletion state.',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(DatabaseFailure('Could not update customer.'));
    }
  }

  String? _clean(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }
}

class _CustomerRuleException implements Exception {
  const _CustomerRuleException(this.message);
  final String message;
}
