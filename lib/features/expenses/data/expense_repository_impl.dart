import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/permissions/branch_access.dart';
import '../../../core/utils/result.dart';
import '../domain/entities/expense_entities.dart';
import '../domain/repositories/expense_repository.dart';

class ExpenseRepositoryImpl implements ExpenseRepository {
  ExpenseRepositoryImpl(this._db);
  final AppDatabase _db;
  final Uuid _uuid = const Uuid();

  BranchAccess get _branchAccess => BranchAccess(_db);

  @override
  Stream<List<ExpenseCategorySummary>> watchCategories({
    required String organizationId,
  }) {
    return (_db.select(_db.expenseCategories)
          ..where(
            (t) =>
                t.organizationId.equals(organizationId) &
                t.deletedAt.isNull(),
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
      return const FailureResult(ValidationFailure('Category name is required.'));
    }
    try {
      final id = _uuid.v4();
      await _db.into(_db.expenseCategories).insert(
            ExpenseCategoriesCompanion.insert(
              id: id,
              organizationId: organizationId,
              name: name,
            ),
          );
      return Success(id);
    } catch (e, s) {
      AppLogger.error('createCategory failed', error: e, stackTrace: s);
      return const FailureResult(DatabaseFailure('Could not create the category.'));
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
      return const FailureResult(ValidationFailure('Amount must be greater than zero.'));
    }
    if (draft.description.trim().isEmpty) {
      return const FailureResult(ValidationFailure('Description is required.'));
    }
    try {
      await _branchAccess.require(
        userId: userId,
        organizationId: organizationId,
        branchId: branchId,
        action: 'record expenses in this branch',
      );
      final id = _uuid.v4();
      await _db.transaction(() async {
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
      });
      return Success(id);
    } on BranchAccessException catch (e) {
      return FailureResult(e.toFailure());
    } catch (e, s) {
      AppLogger.error('recordExpense failed', error: e, stackTrace: s);
      return const FailureResult(DatabaseFailure('Could not record the expense.'));
    }
  }

  @override
  Future<Result<void>> deleteExpense({
    required String organizationId,
    required String expenseId,
    required String userId,
  }) async {
    try {
      final now = DateTime.now();
      final updated = await (_db.update(_db.expenses)
            ..where(
              (t) =>
                  t.id.equals(expenseId) &
                  t.organizationId.equals(organizationId) &
                  t.deletedAt.isNull(),
            ))
          .write(ExpensesCompanion(deletedAt: Value(now)));
      if (updated == 0) return const FailureResult(NotFoundFailure('Expense not found.'));
      // Compensating entry removes the outflow from the ledger.
      await _db.into(_db.financialTransactions).insert(
            FinancialTransactionsCompanion.insert(
              id: _uuid.v4(),
              organizationId: organizationId,
              transactionType: 'expense_reversal',
              referenceType: const Value('expense'),
              referenceId: Value(expenseId),
              amountMinor: 0,
              idempotencyKey: 'expense_reversal:$expenseId',
              createdBy: Value(userId),
              occurredAt: now,
            ),
          );
      return const Success(null);
    } catch (e, s) {
      AppLogger.error('deleteExpense failed', error: e, stackTrace: s);
      return const FailureResult(DatabaseFailure('Could not delete the expense.'));
    }
  }
}
