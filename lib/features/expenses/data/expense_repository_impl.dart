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
import '../domain/entities/expense_entities.dart';
import '../domain/repositories/expense_repository.dart';

class ExpenseRepositoryImpl implements ExpenseRepository {
  ExpenseRepositoryImpl(this._db);
  final AppDatabase _db;
  final Uuid _uuid = const Uuid();

  BranchAccess get _branchAccess => BranchAccess(_db);
  PermissionCheck get _permissions => PermissionCheck(_db);
  SyncOutboxWriter get _syncOutbox =>
      SyncOutboxWriter(SyncOutboxRepositoryImpl(_db));

  @override
  Stream<List<ExpenseCategorySummary>> watchCategories({
    required String organizationId,
  }) {
    return (_db.select(_db.expenseCategories)
          ..where(
            (t) =>
                t.organizationId.equals(organizationId) & t.deletedAt.isNull(),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .watch()
        .map(
          (rows) => rows
              .map(
                (r) => ExpenseCategorySummary(
                  id: r.id,
                  name: r.name,
                  isActive: r.isActive,
                ),
              )
              .toList(),
        );
  }

  @override
  Future<Result<String>> createCategory({
    required String organizationId,
    required String userId,
    required ExpenseCategoryDraft draft,
  }) async {
    final name = draft.name.trim();
    if (name.isEmpty) {
      return const FailureResult(
        ValidationFailure('Category name is required.'),
      );
    }
    try {
      await _requireManageExpenses(
        userId: userId,
        organizationId: organizationId,
      );
      final id = _uuid.v4();
      await _db.into(_db.expenseCategories).insert(
            ExpenseCategoriesCompanion.insert(
              id: id,
              organizationId: organizationId,
              name: name,
            ),
          );
      return Success(id);
    } on _ExpensePermissionException catch (e) {
      return FailureResult(PermissionFailure(e.message));
    } catch (e, s) {
      AppLogger.error('createCategory failed', error: e, stackTrace: s);
      return const FailureResult(
        DatabaseFailure('Could not create the category.'),
      );
    }
  }

  @override
  Stream<List<ExpenseSummary>> watchExpenses({
    required String organizationId,
    required String branchId,
    DateTime? from,
    DateTime? to,
  }) {
    final query = _db.select(_db.expenses).join([
      innerJoin(
        _db.expenseCategories,
        _db.expenseCategories.id.equalsExp(_db.expenses.categoryId),
      ),
      innerJoin(
        _db.users,
        _db.users.id.equalsExp(_db.expenses.createdBy),
      ),
    ])
      ..where(
        _db.expenses.organizationId.equals(organizationId) &
            _db.expenses.branchId.equals(branchId) &
            _db.expenses.deletedAt.isNull(),
      )
      ..orderBy([OrderingTerm.desc(_db.expenses.incurredAt)]);

    if (from != null) {
      query.where(_db.expenses.incurredAt.isBiggerOrEqualValue(from));
    }
    if (to != null) {
      query.where(_db.expenses.incurredAt.isSmallerThanValue(to));
    }

    return query.watch().map(
          (rows) => rows
              .map(
                (r) => ExpenseSummary(
                  id: r.readTable(_db.expenses).id,
                  categoryName: r.readTable(_db.expenseCategories).name,
                  description: r.readTable(_db.expenses).description,
                  amountMinor: r.readTable(_db.expenses).amountMinor,
                  paymentMethod: r.readTable(_db.expenses).paymentMethod,
                  incurredAt: r.readTable(_db.expenses).incurredAt,
                  createdByName: r.readTable(_db.users).displayName,
                  attachmentPath: r.readTable(_db.expenses).attachmentPath,
                ),
              )
              .toList(),
        );
  }

  @override
  Future<Result<String>> recordExpense({
    required String organizationId,
    required String branchId,
    required String userId,
    required ExpenseDraft draft,
  }) async {
    if (draft.amountMinor <= 0) {
      return const FailureResult(
        ValidationFailure('Amount must be greater than zero.'),
      );
    }
    if (draft.description.trim().isEmpty) {
      return const FailureResult(ValidationFailure('Description is required.'));
    }
    if (draft.idempotencyKey.trim().isEmpty) {
      return const FailureResult(
        ValidationFailure('Expense operation identifier is missing.'),
      );
    }
    try {
      await _requireManageExpenses(
        userId: userId,
        organizationId: organizationId,
      );
      await _branchAccess.require(
        userId: userId,
        organizationId: organizationId,
        branchId: branchId,
        action: 'record expenses in this branch',
      );
      final existing = await _expenseByIdempotencyKey(
        organizationId: organizationId,
        idempotencyKey: draft.idempotencyKey,
      );
      if (existing != null) return Success(existing.id);
      final deviceId = await DeviceIdentityService(_db).getOrCreate();
      final id = _uuid.v4();
      final expenseId = await _db.transaction<String>(() async {
        await _requireManageExpenses(
          userId: userId,
          organizationId: organizationId,
        );
        await _branchAccess.require(
          userId: userId,
          organizationId: organizationId,
          branchId: branchId,
          action: 'record expenses in this branch',
        );
        final duplicate = await _expenseByIdempotencyKey(
          organizationId: organizationId,
          idempotencyKey: draft.idempotencyKey,
        );
        if (duplicate != null) return duplicate.id;
        await _db.requireAccountingPeriodOpen(
          organizationId: organizationId,
          occurredAt: draft.incurredAt,
        );
        await _db.into(_db.expenses).insert(
              ExpensesCompanion.insert(
                id: id,
                organizationId: organizationId,
                branchId: branchId,
                categoryId: draft.categoryId,
                description: draft.description.trim(),
                amountMinor: draft.amountMinor,
                paymentMethod: Value(draft.paymentMethod),
                reference: Value(draft.reference?.trim()),
                note: Value(draft.note?.trim()),
                attachmentPath: Value(_cleanAttachment(draft.attachmentPath)),
                idempotencyKey: draft.idempotencyKey,
                createdBy: userId,
                incurredAt: draft.incurredAt,
              ),
            );
        // Write a matching outflow to the financial transaction ledger.
        await _db.into(_db.financialTransactions).insert(
              FinancialTransactionsCompanion.insert(
                id: _uuid.v4(),
                organizationId: organizationId,
                branchId: Value(branchId),
                transactionType: 'expense',
                referenceType: const Value('expense'),
                referenceId: Value(id),
                amountMinor: -draft.amountMinor,
                paymentMethod: Value(draft.paymentMethod),
                idempotencyKey: 'expense:$id',
                createdBy: Value(userId),
                occurredAt: draft.incurredAt,
              ),
            );
        await _syncOutbox.enqueue(
          organizationId: organizationId,
          entityType: 'expense',
          entityId: id,
          operation: SyncOperation.upsert,
          payload: {
            'id': id,
            'branch_id': branchId,
            'category_id': draft.categoryId,
            'amount_minor': draft.amountMinor,
            'incurred_at': draft.incurredAt.toIso8601String(),
            if (_cleanAttachment(draft.attachmentPath) != null)
              'attachment_path': _cleanAttachment(draft.attachmentPath),
          },
          baseVersion: 0,
          localVersion: 1,
          deviceId: deviceId,
          userId: userId,
        );
        final attachmentPath = _cleanAttachment(draft.attachmentPath);
        if (attachmentPath != null) {
          await AuditEventWriter(_db).record(
            organizationId: organizationId,
            branchId: branchId,
            actorUserId: userId,
            action: 'EXPENSE_ATTACHMENT_ADDED',
            entityType: 'expense',
            entityId: id,
            occurredAt: draft.incurredAt,
            details: {
              'attachment_name': _attachmentName(attachmentPath),
            },
          );
        }
        return id;
      });
      return Success(expenseId);
    } on _ExpensePermissionException catch (e) {
      return FailureResult(PermissionFailure(e.message));
    } on BranchAccessException catch (e) {
      return FailureResult(e.toFailure());
    } on StateError catch (e) {
      return FailureResult(ValidationFailure(e.message));
    } catch (e, s) {
      AppLogger.error('recordExpense failed', error: e, stackTrace: s);
      return const FailureResult(
        DatabaseFailure('Could not record the expense.'),
      );
    }
  }

  @override
  Future<Result<void>> deleteExpense({
    required String organizationId,
    required String expenseId,
    required String userId,
  }) async {
    try {
      await _requireManageExpenses(
        userId: userId,
        organizationId: organizationId,
      );
      final now = DateTime.now();
      final deviceId = await DeviceIdentityService(_db).getOrCreate();
      await _db.transaction(() async {
        await _requireManageExpenses(
          userId: userId,
          organizationId: organizationId,
        );
        final expense = await (_db.select(_db.expenses)
              ..where(
                (t) =>
                    t.id.equals(expenseId) &
                    t.organizationId.equals(organizationId) &
                    t.deletedAt.isNull(),
              ))
            .getSingleOrNull();
        if (expense == null) {
          throw const _ExpenseRuleException('Expense not found.');
        }
        await _branchAccess.require(
          userId: userId,
          organizationId: organizationId,
          branchId: expense.branchId,
          action: 'delete expenses from this branch',
        );
        await _db.requireAccountingPeriodOpen(
          organizationId: organizationId,
          occurredAt: now,
        );
        await _db.into(_db.financialTransactions).insert(
              FinancialTransactionsCompanion.insert(
                id: _uuid.v4(),
                organizationId: organizationId,
                branchId: Value(expense.branchId),
                transactionType: 'expense_reversal',
                referenceType: const Value('expense'),
                referenceId: Value(expenseId),
                amountMinor: expense.amountMinor,
                paymentMethod: Value(expense.paymentMethod),
                idempotencyKey:
                    'expense_reversal:$expenseId:${now.microsecondsSinceEpoch}',
                createdBy: Value(userId),
                occurredAt: now,
              ),
            );
        await (_db.update(_db.expenses)..where((t) => t.id.equals(expenseId)))
            .write(
          ExpensesCompanion(
            deletedAt: Value(now),
            updatedAt: Value(now),
            version: Value(expense.version + 1),
          ),
        );
        await AuditEventWriter(_db).record(
          organizationId: organizationId,
          branchId: expense.branchId,
          actorUserId: userId,
          action: 'EXPENSE_DELETED',
          entityType: 'expense',
          entityId: expenseId,
          occurredAt: now,
          details: {
            'amount_minor': expense.amountMinor,
            'deleted': true,
          },
        );
        await _syncOutbox.enqueue(
          organizationId: organizationId,
          entityType: 'expense',
          entityId: expenseId,
          operation: SyncOperation.delete,
          payload: {
            'id': expenseId,
            'deleted_at': now.toIso8601String(),
          },
          baseVersion: expense.version,
          localVersion: expense.version + 1,
          deviceId: deviceId,
          userId: userId,
        );
      });
      return const Success(null);
    } on _ExpensePermissionException catch (e) {
      return FailureResult(PermissionFailure(e.message));
    } on BranchAccessException catch (e) {
      return FailureResult(e.toFailure());
    } on _ExpenseRuleException catch (e) {
      return FailureResult(NotFoundFailure(e.message));
    } on StateError catch (e) {
      return FailureResult(ValidationFailure(e.message));
    } catch (e, s) {
      AppLogger.error('deleteExpense failed', error: e, stackTrace: s);
      return const FailureResult(
        DatabaseFailure('Could not delete the expense.'),
      );
    }
  }

  @override
  Future<Result<void>> restoreExpense({
    required String organizationId,
    required String expenseId,
    required String userId,
  }) async {
    try {
      await _requireManageExpenses(
        userId: userId,
        organizationId: organizationId,
      );
      final now = DateTime.now();
      final deviceId = await DeviceIdentityService(_db).getOrCreate();
      await _db.transaction(() async {
        await _requireManageExpenses(
          userId: userId,
          organizationId: organizationId,
        );
        final expense = await (_db.select(_db.expenses)
              ..where(
                (t) =>
                    t.id.equals(expenseId) &
                    t.organizationId.equals(organizationId),
              ))
            .getSingleOrNull();
        if (expense == null) {
          throw const _ExpenseRuleException('Expense not found.');
        }
        if (expense.deletedAt == null) return;
        await _branchAccess.require(
          userId: userId,
          organizationId: organizationId,
          branchId: expense.branchId,
          action: 'restore expenses in this branch',
        );
        await _db.requireAccountingPeriodOpen(
          organizationId: organizationId,
          occurredAt: now,
        );
        await _db.into(_db.financialTransactions).insert(
              FinancialTransactionsCompanion.insert(
                id: _uuid.v4(),
                organizationId: organizationId,
                branchId: Value(expense.branchId),
                transactionType: 'expense_restore',
                referenceType: const Value('expense'),
                referenceId: Value(expenseId),
                amountMinor: expense.amountMinor,
                paymentMethod: Value(expense.paymentMethod),
                idempotencyKey:
                    'expense_restore:$expenseId:${now.microsecondsSinceEpoch}',
                createdBy: Value(userId),
                occurredAt: now,
              ),
            );
        await (_db.update(_db.expenses)..where((t) => t.id.equals(expenseId)))
            .write(
          ExpensesCompanion(
            deletedAt: const Value(null),
            updatedAt: Value(now),
            version: Value(expense.version + 1),
          ),
        );
        await AuditEventWriter(_db).record(
          organizationId: organizationId,
          branchId: expense.branchId,
          actorUserId: userId,
          action: 'EXPENSE_RESTORED',
          entityType: 'expense',
          entityId: expenseId,
          occurredAt: now,
          details: {
            'amount_minor': expense.amountMinor,
            'deleted': false,
          },
        );
        await _syncOutbox.enqueue(
          organizationId: organizationId,
          entityType: 'expense',
          entityId: expenseId,
          operation: SyncOperation.upsert,
          payload: {
            'id': expenseId,
            'restored': true,
            'updated_at': now.toIso8601String(),
          },
          baseVersion: expense.version,
          localVersion: expense.version + 1,
          deviceId: deviceId,
          userId: userId,
        );
      });
      return const Success(null);
    } on _ExpensePermissionException catch (e) {
      return FailureResult(PermissionFailure(e.message));
    } on BranchAccessException catch (e) {
      return FailureResult(e.toFailure());
    } on _ExpenseRuleException catch (e) {
      return FailureResult(NotFoundFailure(e.message));
    } on StateError catch (e) {
      return FailureResult(ValidationFailure(e.message));
    } catch (e, s) {
      AppLogger.error('restoreExpense failed', error: e, stackTrace: s);
      return const FailureResult(
        DatabaseFailure('Could not restore the expense.'),
      );
    }
  }

  @override
  Future<Result<void>> setExpenseAttachment({
    required String organizationId,
    required String expenseId,
    required String userId,
    required String? attachmentPath,
  }) async {
    try {
      await _requireManageExpenses(
        userId: userId,
        organizationId: organizationId,
      );
      final cleaned = _cleanAttachment(attachmentPath);
      final now = DateTime.now();
      final deviceId = await DeviceIdentityService(_db).getOrCreate();
      await _db.transaction(() async {
        await _requireManageExpenses(
          userId: userId,
          organizationId: organizationId,
        );
        final expense = await (_db.select(_db.expenses)
              ..where(
                (t) =>
                    t.id.equals(expenseId) &
                    t.organizationId.equals(organizationId) &
                    t.deletedAt.isNull(),
              ))
            .getSingleOrNull();
        if (expense == null) {
          throw const _ExpenseRuleException('Expense not found.');
        }
        await _branchAccess.require(
          userId: userId,
          organizationId: organizationId,
          branchId: expense.branchId,
          action: 'change expense attachments in this branch',
        );
        if (_cleanAttachment(expense.attachmentPath) == cleaned) return;
        await (_db.update(_db.expenses)..where((t) => t.id.equals(expenseId)))
            .write(
          ExpensesCompanion(
            attachmentPath: Value(cleaned),
            updatedAt: Value(now),
            version: Value(expense.version + 1),
          ),
        );
        await AuditEventWriter(_db).record(
          organizationId: organizationId,
          branchId: expense.branchId,
          actorUserId: userId,
          action: cleaned == null
              ? 'EXPENSE_ATTACHMENT_REMOVED'
              : 'EXPENSE_ATTACHMENT_ADDED',
          entityType: 'expense',
          entityId: expenseId,
          occurredAt: now,
          details: cleaned == null
              ? const {'removed': true}
              : {'attachment_name': _attachmentName(cleaned)},
        );
        await _syncOutbox.enqueue(
          organizationId: organizationId,
          entityType: 'expense',
          entityId: expenseId,
          operation: SyncOperation.upsert,
          payload: {
            'id': expenseId,
            'attachment_path': cleaned,
            'updated_at': now.toIso8601String(),
          },
          baseVersion: expense.version,
          localVersion: expense.version + 1,
          deviceId: deviceId,
          userId: userId,
        );
      });
      return const Success(null);
    } on _ExpensePermissionException catch (e) {
      return FailureResult(PermissionFailure(e.message));
    } on BranchAccessException catch (e) {
      return FailureResult(e.toFailure());
    } on _ExpenseRuleException catch (e) {
      return FailureResult(NotFoundFailure(e.message));
    } on StateError catch (e) {
      return FailureResult(ValidationFailure(e.message));
    } catch (e, s) {
      AppLogger.error('setExpenseAttachment failed', error: e, stackTrace: s);
      return const FailureResult(
        DatabaseFailure('Could not update the expense attachment.'),
      );
    }
  }

  static String? _cleanAttachment(String? path) {
    final trimmed = path?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }

  static String _attachmentName(String path) {
    final parts = path.split(RegExp(r'[\\/]'));
    final name = parts.isEmpty ? path : parts.last;
    return name.length > 120 ? name.substring(name.length - 120) : name;
  }

  Future<ExpenseRow?> _expenseByIdempotencyKey({
    required String organizationId,
    required String idempotencyKey,
  }) =>
      (_db.select(_db.expenses)
            ..where(
              (t) =>
                  t.organizationId.equals(organizationId) &
                  t.idempotencyKey.equals(idempotencyKey),
            ))
          .getSingleOrNull();

  Future<void> _requireManageExpenses({
    required String userId,
    required String organizationId,
  }) async {
    final allowed = await _permissions.has(
      userId: userId,
      organizationId: organizationId,
      permissionCode: ZxPermission.manageExpenses.code,
    );
    if (!allowed) {
      throw const _ExpensePermissionException(
        'You do not have permission to manage expenses.',
      );
    }
  }
}

class _ExpensePermissionException implements Exception {
  const _ExpensePermissionException(this.message);
  final String message;
}

class _ExpenseRuleException implements Exception {
  const _ExpenseRuleException(this.message);
  final String message;
}
