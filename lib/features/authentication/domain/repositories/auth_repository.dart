import '../../../../core/utils/result.dart';
import '../entities/session_entities.dart';

class OwnerRegistration {
  const OwnerRegistration({
    required this.displayName,
    required this.username,
    required this.password,
    required this.businessName,
    required this.branchName,
  });
  final String displayName;
  final String username;
  final String password;
  final String businessName;
  final String branchName;
}

abstract interface class AuthRepository {
  Future<int> userCount();
  Future<Result<AppUser>> registerOwner(OwnerRegistration registration);
  Future<Result<AppUser>> authenticate(String username, String password);
  Future<AppUser?> userById(String id);
  Future<List<BusinessSummary>> businessesFor(String userId);
  Future<BranchSummary?> mainBranch(String organizationId);
  Future<Set<String>> permissionsFor(String userId, String organizationId);
}
