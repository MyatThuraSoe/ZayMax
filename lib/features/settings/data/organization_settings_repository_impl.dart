import 'package:drift/drift.dart';

import '../../../core/audit/audit_event_writer.dart';
import '../../../core/database/app_database.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/permissions/permission_check.dart';
import '../../../core/permissions/permissions.dart';
import '../../../core/sync/data/sync_outbox_repository_impl.dart';
import '../../../core/sync/data/sync_outbox_writer.dart';
import '../../../core/sync/domain/sync_entities.dart';
import '../../../core/utils/result.dart';
import '../domain/entities/organization_settings_entities.dart';
import '../domain/repositories/organization_settings_repository.dart';

class OrganizationSettingsRepositoryImpl
    implements OrganizationSettingsRepository {
  OrganizationSettingsRepositoryImpl(this._database);

  final AppDatabase _database;

  SyncOutboxWriter get _syncOutbox =>
      SyncOutboxWriter(SyncOutboxRepositoryImpl(_database));

  @override
  Stream<OrganizationSettings> watch(String organizationId) =>
      (_database.select(_database.organizationSettings)
            ..where((row) => row.organizationId.equals(organizationId)))
          .watch()
          .map(
            (rows) => OrganizationSettings.fromRows({
              for (final row in rows) row.key: row.value,
            }),
          );

  @override
  Future<OrganizationSettings> read(String organizationId) async {
    final rows = await (_database.select(_database.organizationSettings)
          ..where((row) => row.organizationId.equals(organizationId)))
        .get();
    return OrganizationSettings.fromRows({
      for (final row in rows) row.key: row.value,
    });
  }

  @override
  Future<Result<void>> setBool({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String key,
    required bool value,
  }) {
    if (!OrgSettingKeys.boolKeys.contains(key)) {
      return Future.value(
        FailureResult(ValidationFailure('Unknown boolean setting "$key".')),
      );
    }
    return _set(
      organizationId: organizationId,
      userId: userId,
      deviceId: deviceId,
      key: key,
      value: value ? 'true' : 'false',
      auditValue: value,
    );
  }

  @override
  Future<Result<void>> setInt({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String key,
    required int value,
  }) {
    if (!OrgSettingKeys.intKeys.contains(key)) {
      return Future.value(
        FailureResult(ValidationFailure('Unknown numeric setting "$key".')),
      );
    }
    if (value < 0) {
      return Future.value(
        const FailureResult(
          ValidationFailure('Setting values cannot be negative.'),
        ),
      );
    }
    if (key == OrgSettingKeys.backupRetentionCount &&
        (value < 3 || value > 500)) {
      return Future.value(
        const FailureResult(
          ValidationFailure('Backup retention must be between 3 and 500.'),
        ),
      );
    }
    if ((key == OrgSettingKeys.discountMaxPercentCashierBp ||
            key == OrgSettingKeys.discountMaxPercentManagerBp) &&
        value > 10000) {
      return Future.value(
        const FailureResult(
          ValidationFailure('Discount caps cannot exceed 100%.'),
        ),
      );
    }
    if (key == OrgSettingKeys.idleLockMinutes && (value < 0 || value > 1440)) {
      return Future.value(
        const FailureResult(
          ValidationFailure('Idle lock minutes must be between 0 and 1440.'),
        ),
      );
    }
    return _set(
      organizationId: organizationId,
      userId: userId,
      deviceId: deviceId,
      key: key,
      value: '$value',
      auditValue: value,
    );
  }

  @override
  Future<Result<void>> setString({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String key,
    required String value,
  }) {
    if (!OrgSettingKeys.stringKeys.contains(key)) {
      return Future.value(
        FailureResult(ValidationFailure('Unknown text setting "$key".')),
      );
    }
    final isValid = switch (key) {
      OrgSettingKeys.backupFrequency =>
        const {'daily', 'weekly', 'monthly'}.contains(value),
      OrgSettingKeys.backupTime =>
        RegExp(r'^(?:[01]\d|2[0-3]):[0-5]\d$').hasMatch(value),
      OrgSettingKeys.backupDestination => value.trim().length <= 500,
      _ => false,
    };
    if (!isValid) {
      return Future.value(
        const FailureResult(ValidationFailure('Enter a valid setting value.')),
      );
    }
    return _set(
      organizationId: organizationId,
      userId: userId,
      deviceId: deviceId,
      key: key,
      value: value,
      auditValue: value,
    );
  }

  Future<Result<void>> _set({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String key,
    required String value,
    required Object auditValue,
  }) async {
    try {
      if (!await PermissionCheck(_database).has(
        userId: userId,
        organizationId: organizationId,
        permissionCode: ZxPermission.manageSettings.code,
      )) {
        return const FailureResult(
          PermissionFailure('You are not allowed to manage settings.'),
        );
      }
      await _database.transaction(() async {
        final existing = await (_database.select(_database.organizationSettings)
              ..where(
                (row) =>
                    row.organizationId.equals(organizationId) &
                    row.key.equals(key),
              ))
            .getSingleOrNull();
        final defaults = OrganizationSettings.defaults;
        final Object oldValue = switch (key) {
          OrgSettingKeys.sharedCashDrawer => defaults.sharedCashDrawer,
          OrgSettingKeys.requireManagerApprovalSharedDrawer =>
            defaults.requireManagerApprovalSharedDrawer,
          OrgSettingKeys.blindDrawerClose => defaults.blindDrawerClose,
          OrgSettingKeys.requireOpenShiftForCash =>
            defaults.requireOpenShiftForCash,
          OrgSettingKeys.cashVarianceToleranceMinor =>
            defaults.cashVarianceToleranceMinor,
          OrgSettingKeys.discountMaxPercentCashierBp =>
            defaults.discountMaxPercentCashierBp,
          OrgSettingKeys.discountMaxPercentManagerBp =>
            defaults.discountMaxPercentManagerBp,
          OrgSettingKeys.stockCountAutoApproveLineValueMinor =>
            defaults.stockCountAutoApproveLineValueMinor,
          OrgSettingKeys.stockCountAutoApproveSheetValueMinor =>
            defaults.stockCountAutoApproveSheetValueMinor,
          OrgSettingKeys.stockCountAutoApproveMaxLines =>
            defaults.stockCountAutoApproveMaxLines,
          OrgSettingKeys.backupFrequency => defaults.backupFrequency,
          OrgSettingKeys.backupTime => defaults.backupTime,
          OrgSettingKeys.backupRetentionCount => defaults.backupRetentionCount,
          OrgSettingKeys.backupEnabled => defaults.backupEnabled,
          OrgSettingKeys.backupDestination => defaults.backupDestination,
          OrgSettingKeys.backupEncryptionEnabled =>
            defaults.backupEncryptionEnabled,
          OrgSettingKeys.idleLockMinutes => defaults.idleLockMinutes,
          _ => value,
        };
        final oldEffective = existing == null
            ? oldValue
            : auditValue is bool
                ? existing.value == 'true'
                : auditValue is String
                    ? existing.value
                    : int.tryParse(existing.value) ?? oldValue;
        final now = DateTime.now();
        final nextVersion = (existing?.version ?? 0) + 1;
        await _database
            .into(_database.organizationSettings)
            .insertOnConflictUpdate(
              OrganizationSettingsCompanion.insert(
                organizationId: organizationId,
                key: key,
                value: value,
                version: Value(nextVersion),
                createdAt: Value(existing?.createdAt ?? now),
                updatedAt: Value(now),
              ),
            );
        await AuditEventWriter(_database).record(
          organizationId: organizationId,
          branchId: null,
          actorUserId: userId,
          action: 'SETTING_CHANGED',
          entityType: 'organization_setting',
          entityId: '$organizationId:$key',
          occurredAt: now,
          details: {'old_value': oldEffective, 'new_value': auditValue},
        );
        await _syncOutbox.enqueue(
          organizationId: organizationId,
          entityType: 'organization_setting',
          entityId: '$organizationId:$key',
          operation: SyncOperation.upsert,
          payload: {
            'organization_id': organizationId,
            'key': key,
            'value': value,
            'updated_at': now.toIso8601String(),
          },
          baseVersion: existing?.version ?? 0,
          localVersion: nextVersion,
          deviceId: deviceId,
          userId: userId,
        );
      });
      return const Success(null);
    } catch (error, stack) {
      AppLogger.error('Setting change failed', error: error, stackTrace: stack);
      return const FailureResult(
        DatabaseFailure('Could not save the setting.'),
      );
    }
  }
}
