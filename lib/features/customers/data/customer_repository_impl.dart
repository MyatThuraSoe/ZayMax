import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/utils/result.dart';
import '../domain/entities/customer_entities.dart';
import '../domain/repositories/customer_repository.dart';

class CustomerRepositoryImpl implements CustomerRepository {
  CustomerRepositoryImpl(this._database);

  final AppDatabase _database;
  final Uuid _uuid = const Uuid();

  @override
  Stream<List<CustomerListItem>> watchCustomers({
    required String organizationId,
    String query = '',
  }) {
    final customerQuery = _database.select(_database.customers)
      ..where(
        (row) =>
            row.organizationId.equals(organizationId) & row.deletedAt.isNull(),
      )
      ..orderBy([(row) => OrderingTerm.asc(row.name)]);
    return customerQuery.watch().asyncMap((rows) async {
      final needle = query.trim().toLowerCase();
      final result = <CustomerListItem>[];
      for (final row in rows) {
        if (needle.isNotEmpty &&
            !row.name.toLowerCase().contains(needle) &&
            !(row.phone ?? '').toLowerCase().contains(needle) &&
            !(row.email ?? '').toLowerCase().contains(needle)) continue;
        final orderRows = await (_database.select(_database.orders)
              ..where(
                (order) =>
                    order.organizationId.equals(organizationId) &
                    order.customerId.equals(row.id),
              ))
            .get();
        final balanceRows = await (_database.select(_database.customerTransactions)
              ..where(
                (entry) =>
                    entry.organizationId.equals(organizationId) &
                    entry.customerId.equals(row.id),
              ))
            .get();
        result.add(
          CustomerListItem(
            id: row.id,
            name: row.name,
            phone: row.phone,
            email: row.email,
            isActive: row.isActive,
            orderCount: orderRows.length,
            balanceMinor:
                balanceRows.fold(0, (sum, entry) => sum + entry.amountMinor),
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
    return row == null
        ? null
        : CustomerDetail(
            id: row.id,
            name: row.name,
            phone: row.phone,
            email: row.email,
            address: row.address,
            isActive: row.isActive,
            createdAt: row.createdAt,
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
        return const FailureResult(ValidationFailure('Customer name is required.'));
      }
      final member = await (_database.select(_database.memberships)
            ..where(
              (row) =>
                  row.organizationId.equals(organizationId) &
                  row.userId.equals(userId) &
                  row.status.equals('active') &
                  row.deletedAt.isNull(),
            ))
          .getSingleOrNull();
      if (member == null) {
        return const FailureResult(PermissionFailure('Business access denied.'));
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
              ),
            );
      } else {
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
            name: Value(name),
            phone: Value(_clean(draft.phone)),
            email: Value(_clean(draft.email)),
            address: Value(_clean(draft.address)),
            updatedAt: Value(DateTime.now()),
            version: const Value.absent(),
          ),
        );
      }
      return Success(id);
    } catch (error, stack) {
      AppLogger.error('Could not save customer.', error: error, stackTrace: stack);
      return const FailureResult(DatabaseFailure('Could not save customer.'));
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
      final current = await customerDetail(
        organizationId: organizationId,
        customerId: customerId,
      );
      if (current == null) {
        return const FailureResult(NotFoundFailure('Customer not found.'));
      }
      final member = await (_database.select(_database.memberships)
            ..where(
              (row) =>
                  row.organizationId.equals(organizationId) &
                  row.userId.equals(userId) &
                  row.status.equals('active'),
            ))
          .getSingleOrNull();
      if (member == null) {
        return const FailureResult(PermissionFailure('Business access denied.'));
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
      AppLogger.error('Could not update customer.', error: error, stackTrace: stack);
      return const FailureResult(DatabaseFailure('Could not update customer.'));
    }
  }

  String? _clean(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }
}
