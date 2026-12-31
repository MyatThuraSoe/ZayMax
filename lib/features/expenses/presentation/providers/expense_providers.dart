import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/undo/undo_service.dart';
import '../../../../core/utils/result.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../data/expense_attachment_store.dart';
import '../../data/expense_repository_impl.dart';
import '../../domain/entities/expense_entities.dart';
import '../../domain/repositories/expense_repository.dart';

final expenseRepositoryProvider = Provider<ExpenseRepository>((ref) {
  return ExpenseRepositoryImpl(ref.watch(appDatabaseProvider));
});

final expenseAttachmentStoreProvider = Provider<ExpenseAttachmentStore>((ref) {
  return const ExpenseAttachmentStore();
});

final expenseCategoriesProvider =
    StreamProvider<List<ExpenseCategorySummary>>((ref) {
  final organizationId = ref.watch(sessionControllerProvider).business?.id;
  if (organizationId == null) return Stream.value(const []);
  return ref.watch(expenseRepositoryProvider).watchCategories(
        organizationId: organizationId,
      );
});

final expensesProvider = StreamProvider<List<ExpenseSummary>>((ref) {
  final session = ref.watch(sessionControllerProvider);
  final organizationId = session.business?.id;
  final branchId = session.branch?.id;
  if (organizationId == null || branchId == null) {
    return Stream.value(const []);
  }
  final hidden = ref.watch(undoControllerProvider);
  return ref
      .watch(expenseRepositoryProvider)
      .watchExpenses(
        organizationId: organizationId,
        branchId: branchId,
      )
      .map(
        (items) => items
            .where((item) => !hidden.contains('expense:${item.id}'))
            .toList(),
      );
});

class ExpenseActions {
  ExpenseActions(this._ref);
  final Ref _ref;

  Future<Result<String>> createCategory(ExpenseCategoryDraft draft) {
    final session = _ref.read(sessionControllerProvider);
    final organizationId = session.business?.id;
    final userId = session.user?.id;
    if (organizationId == null ||
        userId == null ||
        !session.can(ZxPermission.manageExpenses.code)) {
      return Future.value(
        const FailureResult(
          PermissionFailure('You are not allowed to manage expenses.'),
        ),
      );
    }
    return _ref.read(expenseRepositoryProvider).createCategory(
          organizationId: organizationId,
          userId: userId,
          draft: draft,
        );
  }

  Future<Result<String>> record(ExpenseDraft draft) {
    final session = _ref.read(sessionControllerProvider);
    final organizationId = session.business?.id;
    final branchId = session.branch?.id;
    final userId = session.user?.id;
    final branchFailure =
        _ref.read(sessionControllerProvider.notifier).requireBranch(branchId);
    if (organizationId == null ||
        userId == null ||
        branchFailure != null ||
        !session.can(ZxPermission.manageExpenses.code)) {
      return Future.value(
        FailureResult(
          branchFailure ??
              const PermissionFailure(
                'You are not allowed to record expenses.',
              ),
        ),
      );
    }
    return _ref.read(expenseRepositoryProvider).recordExpense(
          organizationId: organizationId,
          branchId: branchId!,
          userId: userId,
          draft: draft,
        );
  }

  Future<Result<void>> deleteExpense(String expenseId) {
    final session = _ref.read(sessionControllerProvider);
    final organizationId = session.business?.id;
    final userId = session.user?.id;
    if (organizationId == null ||
        userId == null ||
        !session.can(ZxPermission.manageExpenses.code)) {
      return Future.value(
        const FailureResult(
          PermissionFailure('You are not allowed to manage expenses.'),
        ),
      );
    }
    return _ref.read(expenseRepositoryProvider).deleteExpense(
          organizationId: organizationId,
          expenseId: expenseId,
          userId: userId,
        );
  }

  Future<Result<void>> restoreExpense(String expenseId) {
    final session = _ref.read(sessionControllerProvider);
    final organizationId = session.business?.id;
    final userId = session.user?.id;
    if (organizationId == null ||
        userId == null ||
        !session.can(ZxPermission.manageExpenses.code)) {
      return Future.value(
        const FailureResult(
          PermissionFailure('You are not allowed to manage expenses.'),
        ),
      );
    }
    return _ref.read(expenseRepositoryProvider).restoreExpense(
          organizationId: organizationId,
          expenseId: expenseId,
          userId: userId,
        );
  }

  Future<Result<void>> setExpenseAttachment(
    String expenseId,
    String? attachmentPath,
  ) {
    final session = _ref.read(sessionControllerProvider);
    final organizationId = session.business?.id;
    final userId = session.user?.id;
    if (organizationId == null ||
        userId == null ||
        !session.can(ZxPermission.manageExpenses.code)) {
      return Future.value(
        const FailureResult(
          PermissionFailure('You are not allowed to manage expenses.'),
        ),
      );
    }
    return _ref.read(expenseRepositoryProvider).setExpenseAttachment(
          organizationId: organizationId,
          expenseId: expenseId,
          userId: userId,
          attachmentPath: attachmentPath,
        );
  }
}

final expenseActionsProvider = Provider(ExpenseActions.new);
