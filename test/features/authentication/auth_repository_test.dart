@Tags(['database'])
library;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zaymax/core/database/app_database.dart';
import 'package:zaymax/core/security/password_hasher.dart';
import 'package:zaymax/core/utils/result.dart';
import 'package:zaymax/features/authentication/data/auth_repository_impl.dart';
import 'package:zaymax/features/authentication/domain/entities/session_entities.dart';
import 'package:zaymax/features/authentication/domain/repositories/auth_repository.dart';

void main() {
  late AppDatabase database;
  late AuthRepositoryImpl repository;
  late AppUser owner;
  late String organizationId;
  late String mainBranchId;
  late String cashierRoleId;

  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    repository = AuthRepositoryImpl(database, PasswordHasher());
    final ownerResult = await repository.registerOwner(
      const OwnerRegistration(
        displayName: 'Shop Owner',
        username: 'owner',
        password: 'owner-password',
        recoveryCode: 'owner-recovery-code',
        businessName: 'Test Shop',
        branchName: 'Main',
      ),
    );
    owner = (ownerResult as Success<AppUser>).value;
    organizationId = (await repository.businessesFor(owner.id)).single.id;
    mainBranchId = (await repository.mainBranch(organizationId))!.id;
    cashierRoleId = (await repository.rolesFor(organizationId))
        .singleWhere((role) => role.name == 'Cashier')
        .id;
  });

  tearDown(() => database.close());

  test('creates employee with role and explicit branch access', () async {
    final result = await repository.createEmployee(
      callerUserId: owner.id,
      organizationId: organizationId,
      displayName: 'Cashier One',
      username: 'cashier',
      password: 'cashier-password',
      roleId: cashierRoleId,
      branchIds: {mainBranchId},
    );

    expect(result, isA<Success<AppUser>>());
    final employee = (result as Success<AppUser>).value;
    expect(
      await repository.authenticate('cashier', 'cashier-password'),
      isA<Success<AppUser>>(),
    );
    expect(
      await repository.branchesFor(employee.id, organizationId),
      hasLength(1),
    );
    expect(
      await repository.permissionsFor(employee.id, organizationId),
      contains('process_sales'),
    );
    final auditEvent = await (database.select(database.auditEvents)
          ..where((row) => row.action.equals('employee.created')))
        .getSingle();
    expect(auditEvent.actorUserId, owner.id);
    expect(auditEvent.entityId, employee.id);
  });

  test('five failed passwords persist a lock that an owner can clear',
      () async {
    final employee = (await repository.createEmployee(
      callerUserId: owner.id,
      organizationId: organizationId,
      displayName: 'Cashier Lockout',
      username: 'cashier-lockout',
      password: 'cashier-password',
      roleId: cashierRoleId,
      branchIds: {mainBranchId},
    ) as Success<AppUser>)
        .value;
    final membership = await (database.select(database.memberships)
          ..where((row) => row.userId.equals(employee.id)))
        .getSingle();

    for (var attempt = 0; attempt < 5; attempt++) {
      expect(
        await repository.authenticate('cashier-lockout', 'wrong-password'),
        isA<FailureResult<AppUser>>(),
      );
    }

    final lockedUser = await (database.select(database.users)
          ..where((row) => row.id.equals(employee.id)))
        .getSingle();
    expect(lockedUser.failedLoginCount, 5);
    expect(lockedUser.lockedUntil, isNotNull);
    expect(
      await repository.authenticate('cashier-lockout', 'cashier-password'),
      isA<FailureResult<AppUser>>(),
    );

    expect(
      await repository.unlockEmployee(
        callerUserId: owner.id,
        organizationId: organizationId,
        membershipId: membership.id,
      ),
      isA<Success<void>>(),
    );
    expect(
      await repository.authenticate('cashier-lockout', 'cashier-password'),
      isA<Success<AppUser>>(),
    );
    final auditActions = (await database.select(database.auditEvents).get())
        .map((row) => row.action);
    expect(auditActions, contains('USER_UNLOCKED'));
  });

  test(
      'deactivation removes business access and owner can reset employee password',
      () async {
    final employee = (await repository.createEmployee(
      callerUserId: owner.id,
      organizationId: organizationId,
      displayName: 'Cashier Two',
      username: 'cashier2',
      password: 'cashier-password',
      roleId: cashierRoleId,
      branchIds: {mainBranchId},
    ) as Success<AppUser>)
        .value;
    final membership = await (database.select(database.memberships)
          ..where((row) => row.userId.equals(employee.id)))
        .getSingle();

    await repository.setQuickPin(
      userId: employee.id,
      currentPassword: 'cashier-password',
      pin: '7412',
    );
    final reset = await repository.resetEmployeePassword(
      callerUserId: owner.id,
      organizationId: organizationId,
      membershipId: membership.id,
      newPassword: 'new-cashier-password',
    );
    expect(reset, isA<Success<void>>());
    expect(
      await repository.authenticate('cashier2', 'new-cashier-password'),
      isA<Success<AppUser>>(),
    );
    expect(
      await repository.authenticateWithPin('cashier2', '7412'),
      isA<FailureResult<AppUser>>(),
    );

    final deactivated = await repository.deactivateEmployee(
      callerUserId: owner.id,
      organizationId: organizationId,
      membershipId: membership.id,
    );
    expect(deactivated, isA<Success<void>>());
    expect(await repository.businessesFor(employee.id), isEmpty);
    expect(
      await repository.permissionsFor(employee.id, organizationId),
      isEmpty,
    );
    final auditActions = (await database.select(database.auditEvents).get())
        .map((row) => row.action)
        .toSet();
    expect(
      auditActions,
      containsAll({
        'employee.created',
        'employee.password_reset',
        'employee.deactivated',
      }),
    );
  });

  test('password change and owner recovery work offline', () async {
    final changed = await repository.changePassword(
      userId: owner.id,
      currentPassword: 'owner-password',
      newPassword: 'changed-password',
      recoveryCode: 'changed-recovery-code',
    );
    expect(changed, isA<Success<void>>());
    expect(
      await repository.authenticate('owner', 'owner-password'),
      isA<FailureResult<AppUser>>(),
    );
    expect(
      await repository.authenticate('owner', 'changed-password'),
      isA<Success<AppUser>>(),
    );

    await repository.setQuickPin(
      userId: owner.id,
      currentPassword: 'changed-password',
      pin: '3691',
    );
    final recovered = await repository.recoverOwnerPassword(
      username: 'owner',
      recoveryCode: 'changed-recovery-code',
      newPassword: 'recovered-password',
    );
    expect(recovered, isA<Success<void>>());
    expect(
      await repository.authenticate('owner', 'recovered-password'),
      isA<Success<AppUser>>(),
    );
    expect(
      await repository.authenticateWithPin('owner', '3691'),
      isA<FailureResult<AppUser>>(),
    );
  });

  test('quick PIN is verified and permits quick account switching', () async {
    final saved = await repository.setQuickPin(
      userId: owner.id,
      currentPassword: 'owner-password',
      pin: '2580',
    );
    expect(saved, isA<Success<void>>());
    expect(
      await repository.authenticateWithPin('owner', '2580'),
      isA<Success<AppUser>>(),
    );
    expect(
      await repository.authenticateWithPin('owner', '0000'),
      isA<FailureResult<AppUser>>(),
    );
    expect(
      await repository.setQuickPin(
        userId: owner.id,
        currentPassword: 'owner-password',
        pin: '12ab',
      ),
      isA<FailureResult<void>>(),
    );
  });
}
