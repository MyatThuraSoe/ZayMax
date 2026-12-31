import 'package:flutter/foundation.dart';

@immutable
class BranchDetail {
  const BranchDetail({
    required this.id,
    required this.organizationId,
    required this.name,
    required this.isMain,
    required this.isActive,
    required this.memberCount,
    required this.stockUnits,
  });

  final String id;
  final String organizationId;
  final String name;
  final bool isMain;
  final bool isActive;

  /// Employees explicitly assigned through member_branches.
  final int memberCount;

  /// Total units currently held in this branch. Used to block deactivation
  /// of a branch that still owns stock.
  final int stockUnits;

  bool get holdsStock => stockUnits > 0;
}

@immutable
class BranchMember {
  const BranchMember({
    required this.membershipId,
    required this.userId,
    required this.displayName,
    required this.username,
    required this.isOwner,
    required this.isActive,
    required this.failedLoginCount,
    required this.lockedUntil,
    required this.roleId,
    required this.roleName,
    required this.branchIds,
  });

  final String membershipId;
  final String userId;
  final String displayName;
  final String username;
  final bool isOwner;
  final bool isActive;
  final int failedLoginCount;
  final DateTime? lockedUntil;
  final String? roleId;
  final String? roleName;

  /// Branches this member is explicitly linked to. Owners are unrestricted
  /// regardless of what this contains.
  final Set<String> branchIds;

  bool hasBranch(String branchId) => isOwner || branchIds.contains(branchId);
}
