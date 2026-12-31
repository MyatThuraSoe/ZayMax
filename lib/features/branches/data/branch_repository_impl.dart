import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/permissions/permissions.dart';
import '../../../core/utils/result.dart';
import '../domain/entities/branch_entities.dart';
import '../domain/repositories/branch_repository.dart';

/// Raised when the caller may not manage branches. Converted to a
/// [PermissionFailure] before it leaves the repository.
class _BranchPermissionException implements Exception {
  const _BranchPermissionException(this.message);
  final String message;
}

class BranchRepositoryImpl implements BranchRepository {
  BranchRepositoryImpl(this._database);

  final AppDatabase _database;
  final Uuid _uuid = const Uuid();

  @override
  Stream<List<BranchDetail>> watchBranches({required String organizationId}) {
    final select = _database.select(_database.branches)
      ..where(
        (row) =>
            row.organizationId.equals(organizationId) & row.deletedAt.isNull(),
      )
      ..orderBy([
        (row) => OrderingTerm.desc(row.isMain),
        (row) => OrderingTerm.asc(row.name),
      ]);

    return select.watch().asyncMap((rows) async {
      final details = <BranchDetail>[];
      for (final row in rows) {
        details.add(
          BranchDetail(
            id: row.id,
            organizationId: row.organizationId,
            name: row.name,
            isMain: row.isMain,
            isActive: row.isActive,
            memberCount: await _memberCount(row.id),
            stockUnits: await _stockUnits(organizationId, row.id),
          ),
        );
      }
      return details;
    });
  }

  Future<int> _memberCount(String branchId) async {
    final count = _database.memberBranches.branchId.count();
    final query = _database.selectOnly(_database.memberBranches)
      ..addColumns([count])
      ..where(_database.memberBranches.branchId.equals(branchId));
    final row = await query.getSingle();
    return row.read(count) ?? 0;
  }

  /// Total units held in a branch. SUM returns null when there are no rows.
  Future<int> _stockUnits(String organizationId, String branchId) async {
    final total = _database.inventoryLevels.quantityOnHand.sum();
    final query = _database.selectOnly(_database.inventoryLevels)
      ..addColumns([total])
      ..where(
        _database.inventoryLevels.organizationId.equals(organizationId) &
            _database.inventoryLevels.branchId.equals(branchId),
      );
    final row = await query.getSingle();
    return row.read(total) ?? 0;
  }

  @override
  Stream<List<BranchMember>> watchMembers({required String organizationId}) {
    final select = _database.select(_database.memberships)
      ..where(
        (row) =>
            row.organizationId.equals(organizationId) & row.deletedAt.isNull(),
      );

    return select.watch().asyncMap((memberships) async {
      final members = <BranchMember>[];
      for (final membership in memberships) {
        final user = await (_database.select(_database.users)
              ..where((row) => row.id.equals(membership.userId)))
            .getSingleOrNull();
        if (user == null) continue;

        final links = await (_database.select(_database.memberBranches)
              ..where((row) => row.membershipId.equals(membership.id)))
            .get();

        final assignedRoles = await (_database.select(_database.memberRoles)
              ..where((row) => row.membershipId.equals(membership.id)))
            .get();
        RoleRow? assignedRole;
        if (assignedRoles.isNotEmpty) {
          assignedRole = await (_database.select(_database.roles)
                ..where((row) => row.id.equals(assignedRoles.first.roleId)))
              .getSingleOrNull();
        }

        members.add(
          BranchMember(
            membershipId: membership.id,
            userId: user.id,
            displayName: user.displayName,
            username: user.username,
            isOwner: membership.isOwner,
            isActive: membership.status == 'active',
            failedLoginCount: user.failedLoginCount,
            lockedUntil: user.lockedUntil,
            roleId: assignedRole?.id,
            roleName: assignedRole?.name,
            branchIds: links.map((row) => row.branchId).toSet(),
          ),
        );
      }
      members.sort((a, b) {
        if (a.isOwner != b.isOwner) return a.isOwner ? -1 : 1;
        return a.displayName.toLowerCase().compareTo(
              b.displayName.toLowerCase(),
            );
      });
      return members;
    });
  }

  /// The UI hides these actions, but hiding is not security: every mutation
  /// re-checks the caller's membership and permissions against the database.
  Future<void> _requireManageBranches({
    required String organizationId,
    required String userId,
    bool allowEmployeeManagement = false,
  }) async {
    final membership = await (_database.select(_database.memberships)
          ..where(
            (row) =>
                row.userId.equals(userId) &
                row.organizationId.equals(organizationId) &
                row.status.equals('active') &
                row.deletedAt.isNull(),
          ))
        .getSingleOrNull();

    if (membership == null) {
      throw const _BranchPermissionException(
        'You are not a member of this business.',
      );
    }
    if (membership.isOwner) return;

    final granted = _database.select(_database.memberRoles).join([
      innerJoin(
        _database.rolePermissions,
        _database.rolePermissions.roleId
            .equalsExp(_database.memberRoles.roleId),
      ),
    ])
      ..where(
        _database.memberRoles.membershipId.equals(membership.id) &
            _database.rolePermissions.permissionCode.isIn(
              allowEmployeeManagement
                  ? [
                      ZxPermission.manageBranches.code,
                      ZxPermission.manageEmployees.code,
                    ]
                  : [ZxPermission.manageBranches.code],
            ),
      )
      ..limit(1);

    if ((await granted.get()).isEmpty) {
      throw const _BranchPermissionException(
        'You do not have permission to manage branches.',
      );
    }
  }

  @override
  Future<Result<String>> createBranch({
    required String organizationId,
    required String userId,
    required String name,
    String? address,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      return const FailureResult(ValidationFailure('Branch name is required.'));
    }

    try {
      return await _database.transaction<Result<String>>(() async {
        await _requireManageBranches(
          organizationId: organizationId,
          userId: userId,
        );

        final duplicate = await (_database.select(_database.branches)
              ..where(
                (row) =>
                    row.organizationId.equals(organizationId) &
                    row.name.lower().equals(trimmed.toLowerCase()) &
                    row.deletedAt.isNull(),
              ))
            .getSingleOrNull();
        if (duplicate != null) {
          return const FailureResult(
            ValidationFailure('A branch with that name already exists.'),
          );
        }

        final id = _uuid.v4();
        await _database.into(_database.branches).insert(
              BranchesCompanion.insert(
                id: id,
                organizationId: organizationId,
                name: trimmed,
                address: Value(_nullableTrim(address)),
                isMain: const Value(false),
              ),
            );
        return Success(id);
      });
    } on _BranchPermissionException catch (error) {
      return FailureResult(PermissionFailure(error.message));
    } catch (error, stackTrace) {
      AppLogger.error(
        'createBranch failed',
        error: error,
        stackTrace: stackTrace,
      );
      return const FailureResult(
        DatabaseFailure('Could not create the branch.'),
      );
    }
  }

  @override
  Future<Result<void>> renameBranch({
    required String organizationId,
    required String userId,
    required String branchId,
    required String name,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      return const FailureResult(ValidationFailure('Branch name is required.'));
    }

    try {
      return await _database.transaction<Result<void>>(() async {
        await _requireManageBranches(
          organizationId: organizationId,
          userId: userId,
        );

        final updated = await (_database.update(_database.branches)
              ..where(
                (row) =>
                    row.id.equals(branchId) &
                    row.organizationId.equals(organizationId) &
                    row.deletedAt.isNull(),
              ))
            .write(
          BranchesCompanion(
            name: Value(trimmed),
            updatedAt: Value(DateTime.now()),
          ),
        );

        if (updated == 0) {
          return const FailureResult(NotFoundFailure('Branch not found.'));
        }
        return const Success(null);
      });
    } on _BranchPermissionException catch (error) {
      return FailureResult(PermissionFailure(error.message));
    } catch (error, stackTrace) {
      AppLogger.error(
        'renameBranch failed',
        error: error,
        stackTrace: stackTrace,
      );
      return const FailureResult(
        DatabaseFailure('Could not rename the branch.'),
      );
    }
  }

  @override
  Future<Result<void>> setBranchActive({
    required String organizationId,
    required String userId,
    required String branchId,
    required bool isActive,
  }) async {
    try {
      return await _database.transaction<Result<void>>(() async {
        await _requireManageBranches(
          organizationId: organizationId,
          userId: userId,
        );

        final branch = await (_database.select(_database.branches)
              ..where(
                (row) =>
                    row.id.equals(branchId) &
                    row.organizationId.equals(organizationId) &
                    row.deletedAt.isNull(),
              ))
            .getSingleOrNull();
        if (branch == null) {
          return const FailureResult(NotFoundFailure('Branch not found.'));
        }

        if (!isActive) {
          if (branch.isMain) {
            return const FailureResult(
              ValidationFailure('The main branch cannot be closed.'),
            );
          }
          final units = await _stockUnits(organizationId, branchId);
          if (units > 0) {
            return FailureResult(
              ValidationFailure(
                'This branch still holds $units units. Transfer the stock '
                'out before closing it.',
              ),
            );
          }
        }

        await (_database.update(_database.branches)
              ..where((row) => row.id.equals(branchId)))
            .write(
          BranchesCompanion(
            isActive: Value(isActive),
            updatedAt: Value(DateTime.now()),
          ),
        );
        return const Success(null);
      });
    } on _BranchPermissionException catch (error) {
      return FailureResult(PermissionFailure(error.message));
    } catch (error, stackTrace) {
      AppLogger.error(
        'setBranchActive failed',
        error: error,
        stackTrace: stackTrace,
      );
      return const FailureResult(
        DatabaseFailure('Could not update the branch.'),
      );
    }
  }

  @override
  Future<Result<void>> setMemberBranches({
    required String organizationId,
    required String userId,
    required String membershipId,
    required Set<String> branchIds,
  }) async {
    try {
      return await _database.transaction<Result<void>>(() async {
        await _requireManageBranches(
          organizationId: organizationId,
          userId: userId,
          allowEmployeeManagement: true,
        );

        final membership = await (_database.select(_database.memberships)
              ..where(
                (row) =>
                    row.id.equals(membershipId) &
                    row.organizationId.equals(organizationId) &
                    row.deletedAt.isNull(),
              ))
            .getSingleOrNull();
        if (membership == null) {
          return const FailureResult(
            NotFoundFailure('That member does not belong to this business.'),
          );
        }

        // Every requested branch must belong to this organization, so a
        // crafted request cannot link a member to another tenant's branch.
        for (final branchId in branchIds) {
          final branch = await (_database.select(_database.branches)
                ..where(
                  (row) =>
                      row.id.equals(branchId) &
                      row.organizationId.equals(organizationId) &
                      row.deletedAt.isNull(),
                ))
              .getSingleOrNull();
          if (branch == null) {
            return const FailureResult(
              ValidationFailure('One of the branches is not valid.'),
            );
          }
        }

        await (_database.delete(_database.memberBranches)
              ..where((row) => row.membershipId.equals(membershipId)))
            .go();

        for (final branchId in branchIds) {
          await _database.into(_database.memberBranches).insert(
                MemberBranchesCompanion.insert(
                  membershipId: membershipId,
                  branchId: branchId,
                ),
              );
        }
        return const Success(null);
      });
    } on _BranchPermissionException catch (error) {
      return FailureResult(PermissionFailure(error.message));
    } catch (error, stackTrace) {
      AppLogger.error(
        'setMemberBranches failed',
        error: error,
        stackTrace: stackTrace,
      );
      return const FailureResult(
        DatabaseFailure('Could not update branch access.'),
      );
    }
  }

  String? _nullableTrim(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }
}
