import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/permissions/permissions.dart';
import '../../../core/security/password_hasher.dart';
import '../../../core/utils/result.dart';
import '../domain/entities/session_entities.dart';
import '../domain/repositories/auth_repository.dart';

class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl(this._database, this._hasher);

  final AppDatabase _database;
  final PasswordHasher _hasher;
  final Uuid _uuid = const Uuid();

  @override
  Future<int> userCount() async {
    final expression = _database.users.id.count();
    final query = _database.selectOnly(_database.users)..addColumns([expression]);
    final row = await query.getSingle();
    return row.read(expression) ?? 0;
  }

  @override
  Future<Result<AppUser>> registerOwner(OwnerRegistration registration) async {
    final username = registration.username.trim().toLowerCase();
    if (registration.displayName.trim().isEmpty ||
        username.isEmpty ||
        registration.businessName.trim().isEmpty ||
        registration.branchName.trim().isEmpty) {
      return const FailureResult(ValidationFailure('All fields are required.'));
    }
    if (registration.password.length < 8) {
      return const FailureResult(
        ValidationFailure('Password must contain at least 8 characters.'),
      );
    }

    final duplicate = await (_database.select(_database.users)
          ..where((t) => t.username.equals(username)))
        .getSingleOrNull();
    if (duplicate != null) {
      return const FailureResult(
        ValidationFailure('That username is already in use.'),
      );
    }

    try {
      final userId = _uuid.v4();
      final organizationId = _uuid.v4();
      final branchId = _uuid.v4();
      final membershipId = _uuid.v4();
      final hash = await _hasher.hash(registration.password);

      await _database.transaction(() async {
        await _database.into(_database.users).insert(
              UsersCompanion.insert(
                id: userId,
                username: username,
                displayName: registration.displayName.trim(),
                passwordHash: hash,
              ),
            );
        await _database.into(_database.organizations).insert(
              OrganizationsCompanion.insert(
                id: organizationId,
                name: registration.businessName.trim(),
                ownerUserId: userId,
              ),
            );
        await _database.into(_database.branches).insert(
              BranchesCompanion.insert(
                id: branchId,
                organizationId: organizationId,
                name: registration.branchName.trim(),
                isMain: const Value(true),
              ),
            );
        await _database.into(_database.memberships).insert(
              MembershipsCompanion.insert(
                id: membershipId,
                userId: userId,
                organizationId: organizationId,
                isOwner: const Value(true),
              ),
            );
        await _seedRoles(organizationId, membershipId);
        await _database.into(_database.memberBranches).insert(
              MemberBranchesCompanion.insert(
                membershipId: membershipId,
                branchId: branchId,
              ),
            );
      });

      return Success(
        AppUser(
          id: userId,
          username: username,
          displayName: registration.displayName.trim(),
        ),
      );
    } catch (error, stack) {
      AppLogger.error('Owner registration failed', error: error, stackTrace: stack);
      return const FailureResult(DatabaseFailure('Could not create the business.'));
    }
  }

  Future<void> _seedRoles(String organizationId, String ownerMembershipId) async {
    for (final entry in DefaultRoles.permissions.entries) {
      final roleId = _uuid.v4();
      await _database.into(_database.roles).insert(
            RolesCompanion.insert(
              id: roleId,
              organizationId: organizationId,
              name: entry.key,
              isSystem: const Value(true),
            ),
          );
      await _database.batch((batch) {
        batch.insertAll(
          _database.rolePermissions,
          [
            for (final permission in entry.value)
              RolePermissionsCompanion.insert(
                roleId: roleId,
                permissionCode: permission.code,
              ),
          ],
        );
      });
      if (entry.key == DefaultRoles.owner) {
        await _database.into(_database.memberRoles).insert(
              MemberRolesCompanion.insert(
                membershipId: ownerMembershipId,
                roleId: roleId,
              ),
            );
      }
    }
  }

  @override
  Future<Result<AppUser>> authenticate(String username, String password) async {
    final user = await (_database.select(_database.users)
          ..where(
            (t) =>
                t.username.equals(username.trim().toLowerCase()) &
                t.deletedAt.isNull(),
          ))
        .getSingleOrNull();
    if (user == null || !user.isActive) {
      return const FailureResult(
        AuthenticationFailure('Incorrect username or password.'),
      );
    }
    if (!await _hasher.verify(password, user.passwordHash)) {
      return const FailureResult(
        AuthenticationFailure('Incorrect username or password.'),
      );
    }
    return Success(_mapUser(user));
  }

  @override
  Future<AppUser?> userById(String id) async {
    final row = await (_database.select(_database.users)
          ..where((t) => t.id.equals(id) & t.deletedAt.isNull()))
        .getSingleOrNull();
    return row == null ? null : _mapUser(row);
  }

  @override
  Future<List<BusinessSummary>> businessesFor(String userId) async {
    final query = _database.select(_database.memberships).join([
      innerJoin(
        _database.organizations,
        _database.organizations.id.equalsExp(_database.memberships.organizationId),
      ),
    ])
      ..where(
        _database.memberships.userId.equals(userId) &
            _database.memberships.deletedAt.isNull() &
            _database.organizations.deletedAt.isNull(),
      );
    final rows = await query.get();
    return rows.map((result) {
      final organization = result.readTable(_database.organizations);
      return BusinessSummary(
        id: organization.id,
        name: organization.name,
        currencyCode: organization.currencyCode,
      );
    }).toList();
  }

  @override
  Future<BranchSummary?> mainBranch(String organizationId) async {
    final row = await (_database.select(_database.branches)
          ..where(
            (t) =>
                t.organizationId.equals(organizationId) &
                t.isMain.equals(true) &
                t.deletedAt.isNull(),
          ))
        .getSingleOrNull();
    return row == null ? null : _mapBranch(row);
  }

  @override
  Future<List<BranchSummary>> branchesFor(
    String userId,
    String organizationId,
  ) async {
    final membership = await (_database.select(_database.memberships)
          ..where(
            (t) =>
                t.userId.equals(userId) &
                t.organizationId.equals(organizationId) &
                t.status.equals('active') &
                t.deletedAt.isNull(),
          ))
        .getSingleOrNull();
    if (membership == null) return const [];

    final permissions = await permissionsFor(userId, organizationId);
    final unrestricted = membership.isOwner ||
        permissions.contains(ZxPermission.manageBranches.code);

    final query = _database.select(_database.branches)
      ..where(
        (t) =>
            t.organizationId.equals(organizationId) &
            t.isActive.equals(true) &
            t.deletedAt.isNull(),
      )
      ..orderBy([
        (t) => OrderingTerm.desc(t.isMain),
        (t) => OrderingTerm.asc(t.name),
      ]);

    if (!unrestricted) {
      final links = await (_database.select(_database.memberBranches)
            ..where((t) => t.membershipId.equals(membership.id)))
          .get();
      final allowedIds = links.map((link) => link.branchId).toSet();
      if (allowedIds.isEmpty) return const [];
      query.where((t) => t.id.isIn(allowedIds));
    }

    final rows = await query.get();
    return rows.map(_mapBranch).toList();
  }

  @override
  Future<Set<String>> permissionsFor(
    String userId,
    String organizationId,
  ) async {
    final membership = await (_database.select(_database.memberships)
          ..where(
            (t) =>
                t.userId.equals(userId) &
                t.organizationId.equals(organizationId) &
                t.deletedAt.isNull(),
          ))
        .getSingleOrNull();
    if (membership == null) return {};
    if (membership.isOwner) {
      return ZxPermission.values.map((permission) => permission.code).toSet();
    }

    final query = _database.select(_database.memberRoles).join([
      innerJoin(
        _database.rolePermissions,
        _database.rolePermissions.roleId.equalsExp(_database.memberRoles.roleId),
      ),
    ])
      ..where(_database.memberRoles.membershipId.equals(membership.id));
    final rows = await query.get();
    return rows
        .map((result) => result.readTable(_database.rolePermissions).permissionCode)
        .toSet();
  }

  AppUser _mapUser(UserRow row) => AppUser(
        id: row.id,
        username: row.username,
        displayName: row.displayName,
      );

  BranchSummary _mapBranch(BranchRow row) => BranchSummary(
        id: row.id,
        organizationId: row.organizationId,
        name: row.name,
        isMain: row.isMain,
      );
}
