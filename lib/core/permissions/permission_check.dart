import 'package:drift/drift.dart';

import '../database/app_database.dart';

/// Repository-level permission lookup. The UI and Actions classes check
/// permissions first for fast feedback; repositories call this inside their
/// write paths so a stale session or a direct call cannot bypass the rule.
class PermissionCheck {
  PermissionCheck(this._database);

  final AppDatabase _database;

  Future<bool> has({
    required String userId,
    required String organizationId,
    required String permissionCode,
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
    if (membership == null) return false;
    if (membership.isOwner) return true;

    final query = _database.select(_database.memberRoles).join([
      innerJoin(
        _database.rolePermissions,
        _database.rolePermissions.roleId
            .equalsExp(_database.memberRoles.roleId),
      ),
    ])
      ..where(
        _database.memberRoles.membershipId.equals(membership.id) &
            _database.rolePermissions.permissionCode.equals(permissionCode),
      );
    final rows = await query.get();
    return rows.isNotEmpty;
  }
}
