@Tags(['database'])
library;

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zaymax/core/database/app_database.dart';
import 'package:zaymax/core/errors/app_failure.dart';
import 'package:zaymax/core/utils/result.dart';
import 'package:zaymax/features/branches/data/branch_repository_impl.dart';

void main() {
  late AppDatabase database;
  late BranchRepositoryImpl branches;

  const organizationId = 'org-1';
  const ownerId = 'owner-1';
  const employeeId = 'employee-1';
  const mainBranchId = 'branch-main';
  const secondBranchId = 'branch-second';
  const employeeMembershipId = 'membership-employee';

  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    branches = BranchRepositoryImpl(database);

    await database.into(database.users).insert(
          UsersCompanion.insert(
            id: ownerId,
            username: 'owner',
            displayName: 'Owner',
            passwordHash: 'x',
          ),
        );
    await database.into(database.users).insert(
          UsersCompanion.insert(
            id: employeeId,
            username: 'employee',
            displayName: 'Employee',
            passwordHash: 'x',
          ),
        );
    await database.into(database.organizations).insert(
          OrganizationsCompanion.insert(
            id: organizationId,
            name: 'Shop',
            ownerUserId: ownerId,
          ),
        );
    await database.into(database.memberships).insert(
          MembershipsCompanion.insert(
            id: 'membership-owner',
            userId: ownerId,
            organizationId: organizationId,
            isOwner: const Value(true),
          ),
        );
    await database.into(database.memberships).insert(
          MembershipsCompanion.insert(
            id: employeeMembershipId,
            userId: employeeId,
            organizationId: organizationId,
          ),
        );
    await database.into(database.branches).insert(
          BranchesCompanion.insert(
            id: mainBranchId,
            organizationId: organizationId,
            name: 'Main',
            isMain: const Value(true),
          ),
        );
    await database.into(database.branches).insert(
          BranchesCompanion.insert(
            id: secondBranchId,
            organizationId: organizationId,
            name: 'Second',
          ),
        );
  });

  tearDown(() => database.close());

  test('main branch cannot be deactivated', () async {
    final result = await branches.setBranchActive(
      organizationId: organizationId,
      userId: ownerId,
      branchId: mainBranchId,
      isActive: false,
    );

    expect(result, isA<FailureResult<void>>());
    expect(
      (result as FailureResult<void>).failure,
      isA<ValidationFailure>(),
    );
    final branch = await (database.select(database.branches)
          ..where((row) => row.id.equals(mainBranchId)))
        .getSingle();
    expect(branch.isActive, isTrue);
  });

  test('branch holding stock cannot be deactivated', () async {
    await _insertProduct(database, organizationId: organizationId);
    await database.into(database.inventoryLevels).insert(
          InventoryLevelsCompanion.insert(
            id: 'level-1',
            organizationId: organizationId,
            branchId: secondBranchId,
            productVariantId: 'variant-1',
            quantityOnHand: const Value(3),
          ),
        );

    final result = await branches.setBranchActive(
      organizationId: organizationId,
      userId: ownerId,
      branchId: secondBranchId,
      isActive: false,
    );

    expect(result, isA<FailureResult<void>>());
    final failure = (result as FailureResult<void>).failure;
    expect(failure, isA<ValidationFailure>());
    expect(failure.message, contains('3 units'));
  });

  test('member branch assignment replaces old links atomically', () async {
    await database.into(database.memberBranches).insert(
          const MemberBranchRow(
            membershipId: employeeMembershipId,
            branchId: mainBranchId,
          ),
        );

    final result = await branches.setMemberBranches(
      organizationId: organizationId,
      userId: ownerId,
      membershipId: employeeMembershipId,
      branchIds: {secondBranchId},
    );

    expect(result, isA<Success<void>>());
    final links = await (database.select(database.memberBranches)
          ..where((row) => row.membershipId.equals(employeeMembershipId)))
        .get();
    expect(links.map((row) => row.branchId).toSet(), {secondBranchId});
  });

  test('empty assignment removes all branch access', () async {
    await database.into(database.memberBranches).insert(
          const MemberBranchRow(
            membershipId: employeeMembershipId,
            branchId: mainBranchId,
          ),
        );

    final result = await branches.setMemberBranches(
      organizationId: organizationId,
      userId: ownerId,
      membershipId: employeeMembershipId,
      branchIds: const {},
    );

    expect(result, isA<Success<void>>());
    expect(await database.select(database.memberBranches).get(), isEmpty);
  });

  test('non-manager cannot create a branch', () async {
    final result = await branches.createBranch(
      organizationId: organizationId,
      userId: employeeId,
      name: 'Forbidden',
    );

    expect(result, isA<FailureResult<String>>());
    expect(
      (result as FailureResult<String>).failure,
      isA<PermissionFailure>(),
    );
    expect(await database.select(database.branches).get(), hasLength(2));
  });

  test('branch assignment rejects a branch from another organization',
      () async {
    const otherOwnerId = 'owner-2';
    const otherOrganizationId = 'org-2';
    const otherBranchId = 'branch-other';
    await database.into(database.users).insert(
          UsersCompanion.insert(
            id: otherOwnerId,
            username: 'owner-2',
            displayName: 'Other owner',
            passwordHash: 'x',
          ),
        );
    await database.into(database.organizations).insert(
          OrganizationsCompanion.insert(
            id: otherOrganizationId,
            name: 'Other shop',
            ownerUserId: otherOwnerId,
          ),
        );
    await database.into(database.branches).insert(
          BranchesCompanion.insert(
            id: otherBranchId,
            organizationId: otherOrganizationId,
            name: 'Other branch',
          ),
        );

    final result = await branches.setMemberBranches(
      organizationId: organizationId,
      userId: ownerId,
      membershipId: employeeMembershipId,
      branchIds: {otherBranchId},
    );

    expect(result, isA<FailureResult<void>>());
    expect(
      (result as FailureResult<void>).failure,
      isA<ValidationFailure>(),
    );
    expect(await database.select(database.memberBranches).get(), isEmpty);
  });
}

Future<void> _insertProduct(
  AppDatabase database, {
  required String organizationId,
}) async {
  await database.into(database.units).insert(
        UnitsCompanion.insert(
          id: 'unit-1',
          organizationId: organizationId,
          name: 'Piece',
          symbol: 'pcs',
        ),
      );
  await database.into(database.products).insert(
        ProductsCompanion.insert(
          id: 'product-1',
          organizationId: organizationId,
          name: 'Product',
          unitId: 'unit-1',
        ),
      );
  await database.into(database.productVariants).insert(
        ProductVariantsCompanion.insert(
          id: 'variant-1',
          organizationId: organizationId,
          productId: 'product-1',
          sku: 'SKU-1',
          costPriceMinor: 100,
          sellingPriceMinor: 200,
        ),
      );
}
