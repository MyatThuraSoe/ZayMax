import '../../../../core/utils/result.dart';
import '../entities/expense_entities.dart';

abstract interface class ExpenseRepository {
  Stream<List<ExpenseCategorySummary>> watchCategories({
    required String organizationId,
  });

  Future<Result<String>> createCategory({
    required String organizationId,
    required String userId,
    required ExpenseCategoryDraft draft,
  });

  Stream<List<ExpenseSummary>> watchExpenses({
    required String organizationId,
    required String branchId,
    DateTime? from,
    DateTime? to,
  });

  Future<Result<String>> recordExpense({
    required String organizationId,
    required String branchId,
    required String userId,
    required ExpenseDraft draft,
  });

  Future<Result<void>> restoreExpense({
    required String organizationId,
    required String expenseId,
    required String userId,
  });

  Future<Result<void>> setExpenseAttachment({
    required String organizationId,
    required String expenseId,
    required String userId,
    required String? attachmentPath,
  });

  Future<Result<void>> deleteExpense({
    required String organizationId,
    required String expenseId,
    required String userId,
  });
}
