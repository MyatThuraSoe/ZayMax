import '../../../../core/utils/result.dart';
import '../entities/branch_entities.dart';

abstract interface class BranchRepository {
  /// Every branch in the organization, including inactive ones, so managers
  /// can reactivate a branch they closed earlier.
  Stream<List<BranchDetail>> watchBranches({required String organizationId});

  /// Active members of the organization with their current branch links.
  Stream<List<BranchMember>> watchMembers({required String organizationId});

  Future<Result<String>> createBranch({
    required String organizationId,
    required String userId,
    required String name,
    String? address,
  });

  Future<Result<void>> renameBranch({
    required String organizationId,
    required String userId,
    required String branchId,
    required String name,
  });

  /// Deactivating is refused for the main branch and for any branch that
  /// still holds stock, so inventory is never orphaned.
  Future<Result<void>> setBranchActive({
    required String organizationId,
    required String userId,
    required String branchId,
    required bool isActive,
  });

  /// Replaces the member's branch links with exactly [branchIds].
  Future<Result<void>> setMemberBranches({
    required String organizationId,
    required String userId,
    required String membershipId,
    required Set<String> branchIds,
  });
}
