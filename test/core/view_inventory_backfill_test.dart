@Tags(['database'])
library;

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zaymax/core/database/app_database.dart';
import 'package:zaymax/core/permissions/permissions.dart';

/// The v7 upgrade adds view_inventory to system roles created before the
/// permission existed. These tests exercise the back-fill directly, which is
/// what the migration calls, so the behaviour is covered without having to
/// materialise an old schema.
void main() {
  late AppDatabase database;

  const organizationId = 'org-1';
  const userId = 'user-1';

  Future<void> insertRole(String id, String name, {bool isSystem = true}) {
    return database.into(database.roles).insert(
          RolesCompanion.insert(
            id: id,
            organizationId: organizationId,
            name: name,
            isSystem: Value(isSystem),
          ),
        );
  }

  Future<Set<String>> permissionsOf(String roleId) async {
    final rows = await (database.select(database.rolePermissions)
          ..where((row) => row.roleId.equals(roleId)))
        .get();
    return rows.map((row) => row.permissionCode).toSet();
  }

  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    await database.into(database.users).insert(
          UsersCompanion.insert(
            id: userId,
            username: 'owner',
            displayName: 'Owner',
            passwordHash: 'x',
          ),
        );
    await database.into(database.organizations).insert(
          OrganizationsCompanion.insert(
            id: organizationId,
            name: 'Shop',
            ownerUserId: userId,
          ),
        );
  });

  tearDown(() => database.close());

  test('back-fill grants view_inventory to pre-v7 system roles', () async {
    await insertRole('role-cashier', DefaultRoles.cashier);
    await insertRole('role-sales', DefaultRoles.salesStaff);

    expect(await permissionsOf('role-cashier'), isEmpty);

    await database.applyViewInventoryBackfill();

    expect(
      await permissionsOf('role-cashier'),
      contains(ZxPermission.viewInventory.code),
    );
    expect(
      await permissionsOf('role-sales'),
      contains(ZxPermission.viewInventory.code),
    );
  });

  test('back-fill leaves custom roles untouched', () async {
    await insertRole('role-custom', 'Weekend Helper', isSystem: false);
    await insertRole(
      'role-cashier-custom',
      DefaultRoles.cashier,
      isSystem: false,
    );

    await database.applyViewInventoryBackfill();

    expect(await permissionsOf('role-custom'), isEmpty);
    expect(await permissionsOf('role-cashier-custom'), isEmpty);
  });

  test('back-fill grants nothing beyond view_inventory', () async {
    await insertRole('role-cashier', DefaultRoles.cashier);

    await database.applyViewInventoryBackfill();

    expect(
      await permissionsOf('role-cashier'),
      {ZxPermission.viewInventory.code},
    );
  });

  test('running the back-fill twice is safe', () async {
    await insertRole('role-cashier', DefaultRoles.cashier);

    await database.applyViewInventoryBackfill();
    await database.applyViewInventoryBackfill();

    final rows = await (database.select(database.rolePermissions)
          ..where((row) => row.roleId.equals('role-cashier')))
        .get();
    expect(rows, hasLength(1));
  });
}
