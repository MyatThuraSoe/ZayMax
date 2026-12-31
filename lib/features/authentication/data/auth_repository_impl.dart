import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/audit/audit_event_writer.dart';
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
  final Map<String, _AuthAttempt> _failedAuthAttempts = {};

  String _authKey(String username) {
    final normalized = username.trim().toLowerCase();
    return normalized.length <= 128 ? normalized : normalized.substring(0, 128);
  }

  Future<void> _waitForAuthAttempt(String key) async {
    final attempt = _failedAuthAttempts[key];
    if (attempt == null) return;
    final now = DateTime.now();
    if (now.difference(attempt.lastFailureAt) > const Duration(minutes: 15)) {
      _failedAuthAttempts.remove(key);
      return;
    }
    if (attempt.failures < 5) return;
    final seconds = attempt.failures >= 10 ? 30 : 1 << (attempt.failures - 5);
    final remaining =
        Duration(seconds: seconds) - now.difference(attempt.lastFailureAt);
    if (!remaining.isNegative) await Future<void>.delayed(remaining);
  }

  void _recordAuthFailure(String key) {
    if (!_failedAuthAttempts.containsKey(key) &&
        _failedAuthAttempts.length >= 1000) {
      _failedAuthAttempts.remove(_failedAuthAttempts.keys.first);
    }
    final now = DateTime.now();
    final previous = _failedAuthAttempts[key];
    final stale = previous != null &&
        now.difference(previous.lastFailureAt) > const Duration(minutes: 15);
    _failedAuthAttempts[key] = _AuthAttempt(
      failures: stale ? 1 : (previous?.failures ?? 0) + 1,
      lastFailureAt: now,
    );
  }

  void _clearAuthFailures(String key) => _failedAuthAttempts.remove(key);

  @override
  Future<int> userCount() async {
    final expression = _database.users.id.count();
    final query = _database.selectOnly(_database.users)
      ..addColumns([expression]);
    final row = await query.getSingle();
    return row.read(expression) ?? 0;
  }

  @override
  Future<Result<AppUser>> registerOwner(OwnerRegistration registration) async {
    final username = registration.username.trim().toLowerCase();
    if (registration.displayName.trim().isEmpty ||
        username.isEmpty ||
        registration.businessName.trim().isEmpty ||
        registration.branchName.trim().isEmpty ||
        registration.recoveryCode.trim().isEmpty) {
      return const FailureResult(ValidationFailure('All fields are required.'));
    }
    if (registration.password.length < 8 ||
        registration.recoveryCode.trim().length < 8) {
      return const FailureResult(
        ValidationFailure(
          'Password and recovery code must contain at least 8 characters.',
        ),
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
      final recoveryHash = await _hasher.hash(registration.recoveryCode.trim());

      await _database.transaction(() async {
        await _database.into(_database.users).insert(
              UsersCompanion.insert(
                id: userId,
                username: username,
                displayName: registration.displayName.trim(),
                passwordHash: hash,
                recoveryHash: Value(recoveryHash),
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
      AppLogger.error(
        'Owner registration failed',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(
        DatabaseFailure('Could not create the business.'),
      );
    }
  }

  Future<void> _seedRoles(
    String organizationId,
    String ownerMembershipId,
  ) async {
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
    final key = _authKey(username);
    await _waitForAuthAttempt(key);
    final user = await (_database.select(_database.users)
          ..where(
            (t) =>
                t.username.equals(username.trim().toLowerCase()) &
                t.deletedAt.isNull(),
          ))
        .getSingleOrNull();
    if (user == null || !user.isActive) {
      _recordAuthFailure(key);
      return const FailureResult(
        AuthenticationFailure('Incorrect username or password.'),
      );
    }
    final lockedMessage = await _activeLockMessage(user);
    if (lockedMessage != null) {
      return FailureResult(AuthenticationFailure(lockedMessage));
    }
    if (!await _hasher.verify(password, user.passwordHash)) {
      _recordAuthFailure(key);
      final message = await _recordPersistentLoginFailure(user.id);
      return FailureResult(
        AuthenticationFailure(message ?? 'Incorrect username or password.'),
      );
    }
    await _clearPersistentLoginFailures(user.id);
    _clearAuthFailures(key);
    return Success(_mapUser(user));
  }

  @override
  Future<Result<AppUser>> authenticateWithPin(
    String username,
    String pin,
  ) async {
    final key = _authKey(username);
    await _waitForAuthAttempt(key);
    final user = await (_database.select(_database.users)
          ..where(
            (row) =>
                row.username.equals(username.trim().toLowerCase()) &
                row.deletedAt.isNull(),
          ))
        .getSingleOrNull();
    if (user == null || !user.isActive) {
      _recordAuthFailure(key);
      return const FailureResult(
        AuthenticationFailure('Incorrect username or quick PIN.'),
      );
    }
    final lockedMessage = await _activeLockMessage(user);
    if (lockedMessage != null) {
      return FailureResult(AuthenticationFailure(lockedMessage));
    }
    if (user.quickPinHash == null ||
        !await _hasher.verify(pin, user.quickPinHash!)) {
      _recordAuthFailure(key);
      final message = await _recordPersistentLoginFailure(user.id);
      return FailureResult(
        AuthenticationFailure(message ?? 'Incorrect username or quick PIN.'),
      );
    }
    await _clearPersistentLoginFailures(user.id);
    _clearAuthFailures(key);
    return Success(_mapUser(user));
  }

  Future<String?> _activeLockMessage(UserRow user) async {
    final now = DateTime.now();
    final lockedUntil = user.lockedUntil;
    if (lockedUntil == null) return null;
    if (lockedUntil.isAfter(now)) return _loginLockMessage(lockedUntil, now);
    await (_database.update(_database.users)
          ..where((row) => row.id.equals(user.id)))
        .write(
      const UsersCompanion(
        failedLoginCount: Value(0),
        lockedUntil: Value(null),
      ),
    );
    return null;
  }

  Future<String?> _recordPersistentLoginFailure(String userId) async {
    return _database.transaction(() async {
      final user = await (_database.select(_database.users)
            ..where((row) => row.id.equals(userId)))
          .getSingle();
      final now = DateTime.now();
      if (user.lockedUntil != null && user.lockedUntil!.isAfter(now)) {
        return _loginLockMessage(user.lockedUntil!, now);
      }
      final failures = user.lockedUntil == null ? user.failedLoginCount : 0;
      final nextCount = failures + 1;
      final lockUntil =
          nextCount >= 5 ? now.add(const Duration(minutes: 15)) : null;
      await (_database.update(_database.users)
            ..where((row) => row.id.equals(userId)))
          .write(
        UsersCompanion(
          failedLoginCount: Value(nextCount),
          lockedUntil: Value(lockUntil),
          updatedAt: Value(now),
        ),
      );
      return lockUntil == null ? null : _loginLockMessage(lockUntil, now);
    });
  }

  Future<void> _clearPersistentLoginFailures(String userId) async {
    await (_database.update(_database.users)
          ..where((row) => row.id.equals(userId)))
        .write(
      UsersCompanion(
        failedLoginCount: const Value(0),
        lockedUntil: const Value(null),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  String _loginLockMessage(DateTime lockedUntil, DateTime now) {
    final remainingSeconds = lockedUntil.difference(now).inSeconds;
    final minutes = (remainingSeconds + 59) ~/ 60;
    return 'Locked — try again in $minutes min.';
  }

  @override
  Future<Result<void>> setQuickPin({
    required String userId,
    required String currentPassword,
    required String pin,
  }) async {
    if (!RegExp(r'^\d{4,8}$').hasMatch(pin)) {
      return const FailureResult(
        ValidationFailure('Quick PIN must contain 4 to 8 digits.'),
      );
    }
    final user = await (_database.select(_database.users)
          ..where(
            (row) =>
                row.id.equals(userId) &
                row.isActive.equals(true) &
                row.deletedAt.isNull(),
          ))
        .getSingleOrNull();
    if (user == null ||
        !await _hasher.verify(currentPassword, user.passwordHash)) {
      return const FailureResult(
        AuthenticationFailure('Current password is incorrect.'),
      );
    }
    final pinHash = await _hasher.hash(pin);
    await (_database.update(_database.users)
          ..where((row) => row.id.equals(userId)))
        .write(
      UsersCompanion(
        quickPinHash: Value(pinHash),
        updatedAt: Value(DateTime.now()),
      ),
    );
    return const Success(null);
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
        _database.organizations.id
            .equalsExp(_database.memberships.organizationId),
      ),
    ])
      ..where(
        _database.memberships.userId.equals(userId) &
            _database.memberships.status.equals('active') &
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
                t.status.equals('active') &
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
        _database.rolePermissions.roleId
            .equalsExp(_database.memberRoles.roleId),
      ),
    ])
      ..where(_database.memberRoles.membershipId.equals(membership.id));
    final rows = await query.get();
    return rows
        .map(
          (result) =>
              result.readTable(_database.rolePermissions).permissionCode,
        )
        .toSet();
  }

  @override
  Future<List<RoleSummary>> rolesFor(String organizationId) async {
    final rows = await (_database.select(_database.roles)
          ..where(
            (row) =>
                row.organizationId.equals(organizationId) &
                row.name.equals(DefaultRoles.owner).not(),
          )
          ..orderBy([(row) => OrderingTerm.asc(row.name)]))
        .get();
    return rows.map((row) => RoleSummary(id: row.id, name: row.name)).toList();
  }

  Future<MembershipRow?> _managementMembership(
    String userId,
    String organizationId,
  ) =>
      (_database.select(_database.memberships)
            ..where(
              (row) =>
                  row.userId.equals(userId) &
                  row.organizationId.equals(organizationId) &
                  row.status.equals('active') &
                  row.deletedAt.isNull(),
            ))
          .getSingleOrNull();

  Future<bool> _canManageEmployees(
    String userId,
    String organizationId,
  ) async {
    final membership = await _managementMembership(userId, organizationId);
    if (membership == null) return false;
    if (membership.isOwner) return true;
    final rows = _database.select(_database.memberRoles).join([
      innerJoin(
        _database.rolePermissions,
        _database.rolePermissions.roleId
            .equalsExp(_database.memberRoles.roleId),
      ),
    ])
      ..where(
        _database.memberRoles.membershipId.equals(membership.id) &
            _database.rolePermissions.permissionCode
                .equals(ZxPermission.manageEmployees.code),
      )
      ..limit(1);
    return (await rows.get()).isNotEmpty;
  }

  @override
  Future<Result<AppUser>> createEmployee({
    required String callerUserId,
    required String organizationId,
    required String displayName,
    required String username,
    required String password,
    required String roleId,
    required Set<String> branchIds,
  }) async {
    final trimmedName = displayName.trim();
    final normalizedUsername = username.trim().toLowerCase();
    if (trimmedName.isEmpty ||
        normalizedUsername.isEmpty ||
        password.length < 8) {
      return const FailureResult(
        ValidationFailure(
          'Name, username, and an 8-character password are required.',
        ),
      );
    }
    if (branchIds.isEmpty) {
      return const FailureResult(
        ValidationFailure('Assign the employee to at least one branch.'),
      );
    }
    try {
      return await _database.transaction<Result<AppUser>>(() async {
        if (!await _canManageEmployees(callerUserId, organizationId)) {
          return const FailureResult(
            PermissionFailure(
              'You do not have permission to manage employees.',
            ),
          );
        }
        final duplicate = await (_database.select(_database.users)
              ..where((row) => row.username.equals(normalizedUsername)))
            .getSingleOrNull();
        if (duplicate != null) {
          return const FailureResult(
            ValidationFailure('That username is already in use.'),
          );
        }
        final role = await (_database.select(_database.roles)
              ..where(
                (row) =>
                    row.id.equals(roleId) &
                    row.organizationId.equals(organizationId) &
                    row.name.equals(DefaultRoles.owner).not(),
              ))
            .getSingleOrNull();
        if (role == null) {
          return const FailureResult(ValidationFailure('Select a valid role.'));
        }
        for (final branchId in branchIds) {
          final branch = await (_database.select(_database.branches)
                ..where(
                  (row) =>
                      row.id.equals(branchId) &
                      row.organizationId.equals(organizationId) &
                      row.isActive.equals(true) &
                      row.deletedAt.isNull(),
                ))
              .getSingleOrNull();
          if (branch == null) {
            return const FailureResult(
              ValidationFailure(
                'Select only active branches in this business.',
              ),
            );
          }
        }
        final userId = _uuid.v4();
        final membershipId = _uuid.v4();
        final passwordHash = await _hasher.hash(password);
        await _database.into(_database.users).insert(
              UsersCompanion.insert(
                id: userId,
                username: normalizedUsername,
                displayName: trimmedName,
                passwordHash: passwordHash,
              ),
            );
        await _database.into(_database.memberships).insert(
              MembershipsCompanion.insert(
                id: membershipId,
                userId: userId,
                organizationId: organizationId,
              ),
            );
        await _database.into(_database.memberRoles).insert(
              MemberRolesCompanion.insert(
                membershipId: membershipId,
                roleId: roleId,
              ),
            );
        for (final branchId in branchIds) {
          await _database.into(_database.memberBranches).insert(
                MemberBranchesCompanion.insert(
                  membershipId: membershipId,
                  branchId: branchId,
                ),
              );
        }
        await AuditEventWriter(_database).record(
          organizationId: organizationId,
          branchId: null,
          actorUserId: callerUserId,
          action: 'employee.created',
          entityType: 'employee',
          entityId: userId,
          referenceType: 'membership',
          referenceId: membershipId,
          occurredAt: DateTime.now(),
          details: {'assigned_branch_count': branchIds.length},
        );
        return Success(
          AppUser(
            id: userId,
            username: normalizedUsername,
            displayName: trimmedName,
          ),
        );
      });
    } catch (error, stack) {
      AppLogger.error(
        'Employee creation failed',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(
        DatabaseFailure('Could not create the employee account.'),
      );
    }
  }

  Future<Result<void>> _withEmployee({
    required String callerUserId,
    required String organizationId,
    required String membershipId,
    required Future<Result<void>> Function(MembershipRow) operation,
  }) async {
    if (!await _canManageEmployees(callerUserId, organizationId)) {
      return const FailureResult(
        PermissionFailure('You do not have permission to manage employees.'),
      );
    }
    final membership = await (_database.select(_database.memberships)
          ..where(
            (row) =>
                row.id.equals(membershipId) &
                row.organizationId.equals(organizationId) &
                row.isOwner.equals(false) &
                row.deletedAt.isNull(),
          ))
        .getSingleOrNull();
    if (membership == null) {
      return const FailureResult(NotFoundFailure('Employee not found.'));
    }
    return operation(membership);
  }

  @override
  Future<Result<void>> assignEmployeeRole({
    required String callerUserId,
    required String organizationId,
    required String membershipId,
    required String roleId,
  }) async {
    try {
      return await _database.transaction(
        () => _withEmployee(
          callerUserId: callerUserId,
          organizationId: organizationId,
          membershipId: membershipId,
          operation: (membership) async {
            final role = await (_database.select(_database.roles)
                  ..where(
                    (row) =>
                        row.id.equals(roleId) &
                        row.organizationId.equals(organizationId) &
                        row.name.equals(DefaultRoles.owner).not(),
                  ))
                .getSingleOrNull();
            if (role == null) {
              return const FailureResult(
                ValidationFailure('Select a valid role.'),
              );
            }
            await (_database.delete(_database.memberRoles)
                  ..where((row) => row.membershipId.equals(membership.id)))
                .go();
            await _database.into(_database.memberRoles).insert(
                  MemberRolesCompanion.insert(
                    membershipId: membership.id,
                    roleId: roleId,
                  ),
                );
            await AuditEventWriter(_database).record(
              organizationId: organizationId,
              branchId: null,
              actorUserId: callerUserId,
              action: 'employee.role_assigned',
              entityType: 'membership',
              entityId: membership.id,
              referenceType: 'role',
              referenceId: roleId,
              occurredAt: DateTime.now(),
            );
            return const Success(null);
          },
        ),
      );
    } catch (error, stack) {
      AppLogger.error(
        'Employee role assignment failed',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(
        DatabaseFailure('Could not update the employee role.'),
      );
    }
  }

  @override
  Future<Result<void>> deactivateEmployee({
    required String callerUserId,
    required String organizationId,
    required String membershipId,
  }) async {
    try {
      return await _database.transaction(
        () => _withEmployee(
          callerUserId: callerUserId,
          organizationId: organizationId,
          membershipId: membershipId,
          operation: (membership) async {
            final openShift = await (_database.select(_database.cashShifts)
                  ..where(
                    (row) =>
                        row.organizationId.equals(organizationId) &
                        row.cashierId.equals(membership.userId) &
                        row.status.equals('open') &
                        row.deletedAt.isNull(),
                  )
                  ..limit(1))
                .getSingleOrNull();
            if (openShift != null) {
              return const FailureResult(
                ValidationFailure(
                  'Close the employee’s open cash shift before deactivation.',
                ),
              );
            }
            await (_database.update(_database.memberships)
                  ..where((row) => row.id.equals(membership.id)))
                .write(const MembershipsCompanion(status: Value('inactive')));
            await AuditEventWriter(_database).record(
              organizationId: organizationId,
              branchId: null,
              actorUserId: callerUserId,
              action: 'employee.deactivated',
              entityType: 'membership',
              entityId: membership.id,
              occurredAt: DateTime.now(),
            );
            return const Success(null);
          },
        ),
      );
    } catch (error, stack) {
      AppLogger.error(
        'Employee deactivation failed',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(
        DatabaseFailure('Could not deactivate the employee.'),
      );
    }
  }

  @override
  Future<Result<void>> resetEmployeePassword({
    required String callerUserId,
    required String organizationId,
    required String membershipId,
    required String newPassword,
  }) async {
    if (newPassword.length < 8) {
      return const FailureResult(
        ValidationFailure('Password must contain at least 8 characters.'),
      );
    }
    try {
      return await _database.transaction(
        () => _withEmployee(
          callerUserId: callerUserId,
          organizationId: organizationId,
          membershipId: membershipId,
          operation: (membership) async {
            final hash = await _hasher.hash(newPassword);
            final resetAt = DateTime.now();
            await (_database.update(_database.users)
                  ..where((row) => row.id.equals(membership.userId)))
                .write(
              UsersCompanion(
                passwordHash: Value(hash),
                quickPinHash: const Value(null),
                updatedAt: Value(resetAt),
              ),
            );
            await AuditEventWriter(_database).record(
              organizationId: organizationId,
              branchId: null,
              actorUserId: callerUserId,
              action: 'employee.password_reset',
              entityType: 'employee',
              entityId: membership.userId,
              referenceType: 'membership',
              referenceId: membership.id,
              occurredAt: resetAt,
            );
            return const Success(null);
          },
        ),
      );
    } catch (error, stack) {
      AppLogger.error(
        'Employee password reset failed',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(
        DatabaseFailure('Could not reset the employee password.'),
      );
    }
  }

  @override
  Future<Result<void>> unlockEmployee({
    required String callerUserId,
    required String organizationId,
    required String membershipId,
  }) async {
    try {
      return await _database.transaction(
        () => _withEmployee(
          callerUserId: callerUserId,
          organizationId: organizationId,
          membershipId: membershipId,
          operation: (membership) async {
            final unlockedAt = DateTime.now();
            await (_database.update(_database.users)
                  ..where((row) => row.id.equals(membership.userId)))
                .write(
              UsersCompanion(
                failedLoginCount: const Value(0),
                lockedUntil: const Value(null),
                updatedAt: Value(unlockedAt),
              ),
            );
            await AuditEventWriter(_database).record(
              organizationId: organizationId,
              branchId: null,
              actorUserId: callerUserId,
              action: 'USER_UNLOCKED',
              entityType: 'employee',
              entityId: membership.userId,
              referenceType: 'membership',
              referenceId: membership.id,
              occurredAt: unlockedAt,
            );
            return const Success(null);
          },
        ),
      );
    } catch (error, stack) {
      AppLogger.error(
        'Employee unlock failed',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(
        DatabaseFailure('Could not unlock the employee.'),
      );
    }
  }

  @override
  Future<Result<EmployeeSalesStats>> employeeSalesStats({
    required String callerUserId,
    required String organizationId,
    required String employeeUserId,
  }) async {
    if (!await _canManageEmployees(callerUserId, organizationId)) {
      return const FailureResult(
        PermissionFailure(
          'You do not have permission to view employee statistics.',
        ),
      );
    }
    try {
      final targetMembership = await (_database.select(_database.memberships)
            ..where(
              (row) =>
                  row.userId.equals(employeeUserId) &
                  row.organizationId.equals(organizationId) &
                  row.deletedAt.isNull(),
            ))
          .getSingleOrNull();
      if (targetMembership == null) {
        return const FailureResult(NotFoundFailure('Employee not found.'));
      }
      final now = DateTime.now();
      final start = DateTime(now.year, now.month, now.day);
      final end = start.add(const Duration(days: 1));
      final aggregate = await _database.customSelect(
        'SELECT COUNT(*) AS total_count, '
        'COALESCE(SUM(total_minor), 0) AS total_revenue, '
        'COALESCE(SUM(CASE WHEN completed_at >= ? AND completed_at < ? '
        'THEN 1 ELSE 0 END), 0) AS today_count, '
        'COALESCE(SUM(CASE WHEN completed_at >= ? AND completed_at < ? '
        'THEN total_minor ELSE 0 END), 0) AS today_revenue '
        'FROM sales WHERE organization_id = ? AND created_by = ? '
        "AND status = 'completed'",
        variables: [
          Variable.withDateTime(start),
          Variable.withDateTime(end),
          Variable.withDateTime(start),
          Variable.withDateTime(end),
          Variable.withString(organizationId),
          Variable.withString(employeeUserId),
        ],
        readsFrom: {_database.sales},
      ).getSingle();
      final recent = await (_database.select(_database.sales)
            ..where(
              (row) =>
                  row.organizationId.equals(organizationId) &
                  row.createdBy.equals(employeeUserId) &
                  row.status.equals('completed') &
                  row.completedAt.isNotNull(),
            )
            ..orderBy([(row) => OrderingTerm.desc(row.completedAt)])
            ..limit(10))
          .get();
      return Success(
        EmployeeSalesStats(
          totalCount: aggregate.read<int>('total_count'),
          totalRevenueMinor: aggregate.read<int>('total_revenue'),
          todayCount: aggregate.read<int>('today_count'),
          todayRevenueMinor: aggregate.read<int>('today_revenue'),
          recentSales: [
            for (final sale in recent)
              EmployeeSaleSummary(
                id: sale.id,
                receiptNumber: sale.receiptNumber,
                totalMinor: sale.totalMinor,
                completedAt: sale.completedAt,
              ),
          ],
        ),
      );
    } catch (error, stack) {
      AppLogger.error(
        'Employee sales statistics failed',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(
        DatabaseFailure('Could not load employee sales statistics.'),
      );
    }
  }

  @override
  Future<Result<void>> changePassword({
    required String userId,
    required String currentPassword,
    required String newPassword,
    String? recoveryCode,
  }) async {
    if (newPassword.length < 8 ||
        (recoveryCode != null && recoveryCode.trim().length < 8)) {
      return const FailureResult(
        ValidationFailure(
          'Password and recovery code must contain at least 8 characters.',
        ),
      );
    }
    final user = await (_database.select(_database.users)
          ..where((row) => row.id.equals(userId) & row.isActive.equals(true)))
        .getSingleOrNull();
    if (user == null ||
        !await _hasher.verify(currentPassword, user.passwordHash)) {
      return const FailureResult(
        AuthenticationFailure('Current password is incorrect.'),
      );
    }
    final recoveryHash = recoveryCode == null
        ? const Value<String?>.absent()
        : Value<String?>(await _hasher.hash(recoveryCode.trim()));
    final values = UsersCompanion(
      passwordHash: Value(await _hasher.hash(newPassword)),
      updatedAt: Value(DateTime.now()),
      recoveryHash: recoveryHash,
    );
    await (_database.update(_database.users)
          ..where((row) => row.id.equals(userId)))
        .write(values);
    return const Success(null);
  }

  @override
  Future<Result<void>> recoverOwnerPassword({
    required String username,
    required String recoveryCode,
    required String newPassword,
  }) async {
    if (newPassword.length < 8) {
      return const FailureResult(
        ValidationFailure('Password must contain at least 8 characters.'),
      );
    }
    final key = _authKey(username);
    await _waitForAuthAttempt(key);
    final user = await (_database.select(_database.users)
          ..where(
            (row) =>
                row.username.equals(username.trim().toLowerCase()) &
                row.isActive.equals(true) &
                row.deletedAt.isNull(),
          ))
        .getSingleOrNull();
    if (user == null ||
        user.recoveryHash == null ||
        !await _hasher.verify(recoveryCode.trim(), user.recoveryHash!)) {
      _recordAuthFailure(key);
      return const FailureResult(
        AuthenticationFailure('Username or recovery code is incorrect.'),
      );
    }
    final ownerMembership = await (_database.select(_database.memberships)
          ..where(
            (row) =>
                row.userId.equals(user.id) &
                row.isOwner.equals(true) &
                row.status.equals('active') &
                row.deletedAt.isNull(),
          ))
        .getSingleOrNull();
    if (ownerMembership == null) {
      _recordAuthFailure(key);
      return const FailureResult(
        AuthenticationFailure(
          'Owner recovery is not available for this account.',
        ),
      );
    }
    final hash = await _hasher.hash(newPassword);
    await (_database.update(_database.users)
          ..where((row) => row.id.equals(user.id)))
        .write(
      UsersCompanion(
        passwordHash: Value(hash),
        quickPinHash: const Value(null),
        updatedAt: Value(DateTime.now()),
      ),
    );
    _clearAuthFailures(key);
    return const Success(null);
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

class _AuthAttempt {
  const _AuthAttempt({required this.failures, required this.lastFailureAt});

  final int failures;
  final DateTime lastFailureAt;
}
