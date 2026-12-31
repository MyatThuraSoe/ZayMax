@Tags(['database'])
library;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zaymax/core/audit/audit_event_writer.dart';
import 'package:zaymax/core/database/app_database.dart';
import 'package:zaymax/core/security/password_hasher.dart';
import 'package:zaymax/core/utils/result.dart';
import 'package:zaymax/features/authentication/data/auth_repository_impl.dart';
import 'package:zaymax/features/authentication/domain/entities/session_entities.dart';
import 'package:zaymax/features/authentication/domain/repositories/auth_repository.dart';
import 'package:zaymax/features/settings/data/audit_log_repository_impl.dart';
import 'package:zaymax/features/settings/data/organization_settings_repository_impl.dart';
import 'package:zaymax/features/settings/domain/entities/organization_settings_entities.dart';

void main() {
  late AppDatabase database;
  late String userId;
  late String organizationId;

  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    final auth = AuthRepositoryImpl(database, PasswordHasher());
    final result = await auth.registerOwner(
      const OwnerRegistration(
        displayName: 'Shop Owner',
        username: 'owner',
        password: 'owner-password',
        recoveryCode: 'owner-recovery-code',
        businessName: 'Test Shop',
        branchName: 'Main',
      ),
    );
    userId = (result as Success<AppUser>).value.id;
    organizationId = (await auth.businessesFor(userId)).single.id;
  });

  tearDown(() => database.close());

  test('organization settings persist with audit and outbox records', () async {
    final repository = OrganizationSettingsRepositoryImpl(database);
    expect(
      (await repository.read(organizationId)).requireOpenShiftForCash,
      isTrue,
    );
    expect(
      await repository.setBool(
        organizationId: organizationId,
        userId: userId,
        deviceId: 'device-1',
        key: OrgSettingKeys.requireOpenShiftForCash,
        value: false,
      ),
      isA<Success<void>>(),
    );
    expect(
      await repository.setString(
        organizationId: organizationId,
        userId: userId,
        deviceId: 'device-1',
        key: OrgSettingKeys.backupFrequency,
        value: 'weekly',
      ),
      isA<Success<void>>(),
    );
    expect(
      await repository.setInt(
        organizationId: organizationId,
        userId: userId,
        deviceId: 'device-1',
        key: OrgSettingKeys.backupRetentionCount,
        value: 500,
      ),
      isA<Success<void>>(),
    );
    expect(
      (await repository.read(organizationId)).requireOpenShiftForCash,
      isFalse,
    );
    final settings = await repository.read(organizationId);
    expect(settings.backupFrequency, 'weekly');
    expect(settings.backupRetentionCount, 500);

    final auditRows = await (database.select(database.auditEvents)
          ..where((row) => row.action.equals('SETTING_CHANGED')))
        .get();
    final audit = auditRows.singleWhere(
      (row) =>
          row.entityId == '$organizationId:${OrgSettingKeys.backupFrequency}',
    );
    expect(audit.detailsJson, contains('daily'));
    expect(audit.detailsJson, contains('weekly'));
    final outboxCount = await database
        .customSelect(
          'SELECT COUNT(*) AS entry_count FROM sync_outbox',
        )
        .getSingle();
    expect(outboxCount.read<int>('entry_count'), 3);
  });

  test('owner purge removes only expired audit entries and remains auditable',
      () async {
    final writer = AuditEventWriter(database);
    final now = DateTime.now();
    await writer.record(
      organizationId: organizationId,
      branchId: null,
      actorUserId: userId,
      action: 'EXPIRED_EVENT',
      entityType: 'test',
      entityId: 'old',
      occurredAt: now.subtract(const Duration(days: 40)),
    );
    await writer.record(
      organizationId: organizationId,
      branchId: null,
      actorUserId: userId,
      action: 'RECENT_EVENT',
      entityType: 'test',
      entityId: 'recent',
      occurredAt: now.subtract(const Duration(days: 1)),
    );

    final repository = AuditLogRepositoryImpl(database);
    expect(
      await repository.countOlderThan(organizationId: organizationId, days: 30),
      1,
    );
    final result = await repository.purgeOlderThan(
      organizationId: organizationId,
      ownerUserId: userId,
      days: 30,
    );
    expect(result, isA<Success<int>>());
    expect((result as Success<int>).value, 1);

    final actions = (await (database.select(database.auditEvents)
              ..where((row) => row.organizationId.equals(organizationId)))
            .get())
        .map((row) => row.action)
        .toSet();
    expect(actions, containsAll({'RECENT_EVENT', 'AUDIT_LOG_PURGE'}));
    expect(actions, isNot(contains('EXPIRED_EVENT')));
  });
}
