import '../../../../core/utils/result.dart';
import '../entities/session_entities.dart';

class OwnerRegistration {
  const OwnerRegistration({
    required this.displayName,
    required this.username,
    required this.password,
    required this.businessName,
    required this.branchName,
    required this.recoveryCode,
  });
  final String displayName;
  final String username;
  final String password;
  final String businessName;
  final String branchName;
  final String recoveryCode;
}

abstract interface class AuthRepository {
  Future<int> userCount();
  Future<Result<AppUser>> registerOwner(OwnerRegistration registration);
  Future<Result<AppUser>> authenticate(String username, String password);
  Future<Result<AppUser>> authenticateWithPin(String username, String pin);
  Future<Result<void>> setQuickPin({
    required String userId,
    required String currentPassword,
    required String pin,
  });
  Future<AppUser?> userById(String id);
  Future<List<BusinessSummary>> businessesFor(String userId);
  Future<BranchSummary?> mainBranch(String organizationId);

  /// Active branches this user is authorised to use in the organization.
  /// Owners receive every active branch; employees receive only branches
  /// explicitly linked through member_branches.
  Future<List<BranchSummary>> branchesFor(
    String userId,
    String organizationId,
  );

  Future<Set<String>> permissionsFor(String userId, String organizationId);
  Future<List<RoleSummary>> rolesFor(String organizationId);
  Future<Result<AppUser>> createEmployee({
    required String callerUserId,
    required String organizationId,
    required String displayName,
    required String username,
    required String password,
    required String roleId,
    required Set<String> branchIds,
  });
  Future<Result<void>> assignEmployeeRole({
    required String callerUserId,
    required String organizationId,
    required String membershipId,
    required String roleId,
  });
  Future<Result<void>> deactivateEmployee({
    required String callerUserId,
    required String organizationId,
    required String membershipId,
  });
  Future<Result<void>> resetEmployeePassword({
    required String callerUserId,
    required String organizationId,
    required String membershipId,
    required String newPassword,
  });
  Future<Result<void>> unlockEmployee({
    required String callerUserId,
    required String organizationId,
    required String membershipId,
  });
  Future<Result<EmployeeSalesStats>> employeeSalesStats({
    required String callerUserId,
    required String organizationId,
    required String employeeUserId,
  });
  Future<Result<void>> changePassword({
    required String userId,
    required String currentPassword,
    required String newPassword,
    String? recoveryCode,
  });
  Future<Result<void>> recoverOwnerPassword({
    required String username,
    required String recoveryCode,
    required String newPassword,
  });
}
