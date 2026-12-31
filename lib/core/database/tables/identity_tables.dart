import 'package:drift/drift.dart';

@DataClassName('AppSettingRow')
class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();
  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

/// Organization-scoped settings. Device-level keys stay in [AppSettings].
@DataClassName('OrganizationSettingRow')
class OrganizationSettings extends Table {
  TextColumn get organizationId => text().references(Organizations, #id)();
  TextColumn get key => text()();
  TextColumn get value => text()();
  IntColumn get version => integer().withDefault(const Constant(1))();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();

  @override
  Set<Column<Object>> get primaryKey => {organizationId, key};
}

@DataClassName('UserRow')
class Users extends Table {
  TextColumn get id => text()();
  TextColumn get username => text().unique()();
  TextColumn get displayName => text()();
  TextColumn get passwordHash => text()();
  TextColumn get recoveryHash => text().nullable()();
  TextColumn get quickPinHash => text().nullable()();
  TextColumn get email => text().nullable()();
  TextColumn get phone => text().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  IntColumn get failedLoginCount => integer().withDefault(const Constant(0))();
  DateTimeColumn get lockedUntil => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('OrganizationRow')
class Organizations extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get ownerUserId => text().references(Users, #id)();
  TextColumn get currencyCode => text().withDefault(const Constant('MMK'))();
  TextColumn get shopType => text().withDefault(const Constant('OTHER'))();
  TextColumn get address => text().nullable()();
  TextColumn get phone => text().nullable()();
  TextColumn get email => text().nullable()();
  IntColumn get taxPercentageBasisPoints =>
      integer().withDefault(const Constant(0))();
  BoolColumn get discountEnabled =>
      boolean().withDefault(const Constant(false))();
  TextColumn get discountType =>
      text().withDefault(const Constant('PERCENTAGE'))();
  IntColumn get discountValue => integer().withDefault(const Constant(0))();
  TextColumn get logoPath => text().nullable()();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('BranchRow')
class Branches extends Table {
  TextColumn get id => text()();
  TextColumn get organizationId => text().references(Organizations, #id)();
  TextColumn get name => text()();
  TextColumn get address => text().nullable()();
  BoolColumn get isMain => boolean().withDefault(const Constant(false))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('MembershipRow')
class Memberships extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text().references(Users, #id)();
  TextColumn get organizationId => text().references(Organizations, #id)();
  BoolColumn get isOwner => boolean().withDefault(const Constant(false))();
  TextColumn get status => text().withDefault(const Constant('active'))();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('PermissionRow')
class Permissions extends Table {
  TextColumn get code => text()();
  TextColumn get description => text()();

  @override
  Set<Column<Object>> get primaryKey => {code};
}

@DataClassName('RoleRow')
class Roles extends Table {
  TextColumn get id => text()();
  TextColumn get organizationId => text().references(Organizations, #id)();
  TextColumn get name => text()();
  BoolColumn get isSystem => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('RolePermissionRow')
class RolePermissions extends Table {
  TextColumn get roleId => text().references(Roles, #id)();
  TextColumn get permissionCode => text().references(Permissions, #code)();

  @override
  Set<Column<Object>> get primaryKey => {roleId, permissionCode};
}

@DataClassName('MemberRoleRow')
class MemberRoles extends Table {
  TextColumn get membershipId => text().references(Memberships, #id)();
  TextColumn get roleId => text().references(Roles, #id)();

  @override
  Set<Column<Object>> get primaryKey => {membershipId, roleId};
}

@DataClassName('MemberBranchRow')
class MemberBranches extends Table {
  TextColumn get membershipId => text().references(Memberships, #id)();
  TextColumn get branchId => text().references(Branches, #id)();

  @override
  Set<Column<Object>> get primaryKey => {membershipId, branchId};
}
