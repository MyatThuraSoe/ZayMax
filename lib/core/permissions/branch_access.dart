import 'package:drift/drift.dart';

import '../database/app_database.dart';
import '../errors/app_failure.dart';
import 'permissions.dart';

/// Thrown by [BranchAccess.require] when the user is not allowed to act in
/// the requested branch. Repositories convert it into a [PermissionFailure].
class BranchAccessException implements Exception {
  const BranchAccessException(this.message);
  final String message;

  PermissionFailure toFailure() => PermissionFailure(message);

  @override
  String toString() => 'BranchAccessException: $message';
}

/// Database-level branch authorisation.
///
/// A user may act in a branch when any of the following holds:
/// 1. They are the owner of the organization (memberships.is_owner).
/// 2. One of their roles grants manage_branches.
/// 3. member_branches links their membership to the branch.
///
/// The branch must also belong to the organization, be active and not
/// soft-deleted. The check is a plain query so it can run inside a
/// transaction; it never trusts anything the UI sends.
class BranchAccess {
  BranchAccess(this._database);

  final AppDatabase _database;

  Future<bool> isAllowed({
    required String userId,
    required String organizationId,
    required String branchId,
  }) async {
    final branch = await (_database.select(_database.branches)
          ..where(
            (row) =>
                row.id.equals(branchId) &
                row.organizationId.equals(organizationId) &
                row.isActive.equals(true) &
                row.deletedAt.isNull(),
          ))
        .getSingleOrNull();
    if (branch == null) return false;

    final membership = await (_database.select(_database.memberships)
          ..where(
            (row) =>
                row.userId.equals(userId) &
                row.organizationId.equals(organizationId) &
                row.status.equals('active') &
                row.deletedAt.isNull(),
          ))
        .getSingleOrNull();
    if (membership == null) return false;
    if (membership.isOwner) return true;

    final managesBranches = _database.select(_database.memberRoles).join([
      innerJoin(
        _database.rolePermissions,
        _database.rolePermissions.roleId
            .equalsExp(_database.memberRoles.roleId),
      ),
    ])
      ..where(
        _database.memberRoles.membershipId.equals(membership.id) &
            _database.rolePermissions.permissionCode
                .equals(ZxPermission.manageBranches.code),
      )
      ..limit(1);
    if ((await managesBranches.get()).isNotEmpty) return true;

    final link = await (_database.select(_database.memberBranches)
          ..where(
            (row) =>
                row.membershipId.equals(membership.id) &
                row.branchId.equals(branchId),
          ))
        .getSingleOrNull();
    return link != null;
  }

  /// Throws [BranchAccessException] unless the user may act in the branch.
  Future<void> require({
    required String userId,
    required String organizationId,
    required String branchId,
    String action = 'work in this branch',
  }) async {
    final allowed = await isAllowed(
      userId: userId,
      organizationId: organizationId,
      branchId: branchId,
    );
    if (!allowed) {
      throw BranchAccessException('You are not allowed to $action.');
    }
  }
}
