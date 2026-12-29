import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/utils/result.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../data/branch_repository_impl.dart';
import '../../domain/entities/branch_entities.dart';
import '../../domain/repositories/branch_repository.dart';

final branchRepositoryProvider = Provider<BranchRepository>((ref) {
  return BranchRepositoryImpl(ref.watch(appDatabaseProvider));
});

final organizationBranchesProvider = StreamProvider<List<BranchDetail>>((ref) {
  final organizationId = ref.watch(sessionControllerProvider).business?.id;
  if (organizationId == null) return Stream.value(const []);
  return ref
      .watch(branchRepositoryProvider)
      .watchBranches(organizationId: organizationId);
});

final organizationMembersProvider = StreamProvider<List<BranchMember>>((ref) {
  final organizationId = ref.watch(sessionControllerProvider).business?.id;
  if (organizationId == null) return Stream.value(const []);
  return ref
      .watch(branchRepositoryProvider)
      .watchMembers(organizationId: organizationId);
});

class BranchActions {
  BranchActions(this._ref);
  final Ref _ref;

  /// Resolves the caller, then refuses early when the permission is missing.
  /// The repository repeats this check against the database.
  Result<_Caller> _caller({bool employeeManagement = false}) {
    final session = _ref.read(sessionControllerProvider);
    final organizationId = session.business?.id;
    final userId = session.user?.id;
    if (organizationId == null || userId == null) {
      return const FailureResult(
        AuthenticationFailure('No active business session.'),
      );
    }
    if (!session.can(ZxPermission.manageBranches.code) &&
        !(employeeManagement &&
            session.can(ZxPermission.manageEmployees.code))) {
      return const FailureResult(
        PermissionFailure('You do not have permission to manage branches.'),
      );
    }
    return Success(_Caller(organizationId, userId));
  }

  Future<Result<String>> create({required String name, String? address}) async {
    final caller = _caller();
    if (caller is FailureResult<_Caller>) {
      return FailureResult(caller.failure);
    }
    final value = (caller as Success<_Caller>).value;
    final result = await _ref.read(branchRepositoryProvider).createBranch(
          organizationId: value.organizationId,
          userId: value.userId,
          name: name,
          address: address,
        );
    await _refreshSession(result);
    return result;
  }

  Future<Result<void>> rename({
    required String branchId,
    required String name,
  }) async {
    final caller = _caller();
    if (caller is FailureResult<_Caller>) {
      return FailureResult(caller.failure);
    }
    final value = (caller as Success<_Caller>).value;
    final result = await _ref.read(branchRepositoryProvider).renameBranch(
          organizationId: value.organizationId,
          userId: value.userId,
          branchId: branchId,
          name: name,
        );
    await _refreshSession(result);
    return result;
  }

  Future<Result<void>> setActive({
    required String branchId,
    required bool isActive,
  }) async {
    final caller = _caller();
    if (caller is FailureResult<_Caller>) {
      return FailureResult(caller.failure);
    }
    final value = (caller as Success<_Caller>).value;
    final result = await _ref.read(branchRepositoryProvider).setBranchActive(
          organizationId: value.organizationId,
          userId: value.userId,
          branchId: branchId,
          isActive: isActive,
        );
    await _refreshSession(result);
    return result;
  }

  Future<Result<void>> setMemberBranches({
    required String membershipId,
    required Set<String> branchIds,
  }) async {
    final caller = _caller(employeeManagement: true);
    if (caller is FailureResult<_Caller>) {
      return FailureResult(caller.failure);
    }
    final value = (caller as Success<_Caller>).value;
    final result = await _ref.read(branchRepositoryProvider).setMemberBranches(
          organizationId: value.organizationId,
          userId: value.userId,
          membershipId: membershipId,
          branchIds: branchIds,
        );
    await _refreshSession(result);
    return result;
  }

  /// Branch changes alter what the current user may reach, so the session's
  /// allowed-branch list is reloaded after every successful mutation.
  Future<void> _refreshSession(Result<Object?> result) async {
    await result.fold(
      (_) async {},
      (_) => _ref.read(sessionControllerProvider.notifier).refreshAccess(),
    );
  }
}

class _Caller {
  const _Caller(this.organizationId, this.userId);
  final String organizationId;
  final String userId;
}

final branchActionsProvider = Provider<BranchActions>(BranchActions.new);
