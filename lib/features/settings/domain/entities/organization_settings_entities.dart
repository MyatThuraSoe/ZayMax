import 'package:flutter/foundation.dart';

/// Organization-scoped setting keys. Values are stored as text in the
/// `organization_settings` table and parsed through [OrganizationSettings].
abstract final class OrgSettingKeys {
  static const sharedCashDrawer = 'shared_cash_drawer';
  static const requireManagerApprovalSharedDrawer =
      'require_manager_approval_shared_drawer';
  static const blindDrawerClose = 'blind_drawer_close';
  static const requireOpenShiftForCash = 'require_open_shift_for_cash';
  static const cashVarianceToleranceMinor = 'cash_variance_tolerance_minor';
  static const discountMaxPercentCashierBp = 'discount_max_percent_cashier_bp';
  static const discountMaxPercentManagerBp = 'discount_max_percent_manager_bp';
  static const stockCountAutoApproveLineValueMinor =
      'stock_count_auto_approve_line_value_minor';
  static const stockCountAutoApproveSheetValueMinor =
      'stock_count_auto_approve_sheet_value_minor';
  static const stockCountAutoApproveMaxLines =
      'stock_count_auto_approve_max_lines';
  static const backupFrequency = 'backup_frequency';
  static const backupTime = 'backup_time';
  static const backupRetentionCount = 'backup_retention_count';
  static const backupEnabled = 'backup_enabled';
  static const backupDestination = 'backup_destination';
  static const backupEncryptionEnabled = 'backup_encryption_enabled';
  static const idleLockMinutes = 'idle_lock_minutes';

  static const boolKeys = {
    sharedCashDrawer,
    requireManagerApprovalSharedDrawer,
    blindDrawerClose,
    requireOpenShiftForCash,
    backupEnabled,
    backupEncryptionEnabled,
  };

  static const intKeys = {
    cashVarianceToleranceMinor,
    discountMaxPercentCashierBp,
    discountMaxPercentManagerBp,
    stockCountAutoApproveLineValueMinor,
    stockCountAutoApproveSheetValueMinor,
    stockCountAutoApproveMaxLines,
    backupRetentionCount,
    idleLockMinutes,
  };

  static const stringKeys = {
    backupFrequency,
    backupTime,
    backupDestination,
  };
  static const allKeys = {...boolKeys, ...intKeys, ...stringKeys};
}

@immutable
class OrganizationSettings {
  const OrganizationSettings({
    this.sharedCashDrawer = false,
    this.requireManagerApprovalSharedDrawer = false,
    this.blindDrawerClose = false,
    this.requireOpenShiftForCash = true,
    this.cashVarianceToleranceMinor = 1000,
    this.discountMaxPercentCashierBp = 1000,
    this.discountMaxPercentManagerBp = 3000,
    this.stockCountAutoApproveLineValueMinor = 0,
    this.stockCountAutoApproveSheetValueMinor = 0,
    this.stockCountAutoApproveMaxLines = 0,
    this.backupFrequency = 'daily',
    this.backupTime = '02:00',
    this.backupRetentionCount = 30,
    this.backupEnabled = true,
    this.backupDestination = '',
    this.backupEncryptionEnabled = false,
    this.idleLockMinutes = 0,
  });

  final bool sharedCashDrawer;
  final bool requireManagerApprovalSharedDrawer;
  final bool blindDrawerClose;
  final bool requireOpenShiftForCash;
  final int cashVarianceToleranceMinor;
  final int discountMaxPercentCashierBp;
  final int discountMaxPercentManagerBp;
  final int stockCountAutoApproveLineValueMinor;
  final int stockCountAutoApproveSheetValueMinor;
  final int stockCountAutoApproveMaxLines;
  final String backupFrequency;
  final String backupTime;
  final int backupRetentionCount;
  final bool backupEnabled;
  final String backupDestination;
  final bool backupEncryptionEnabled;
  final int idleLockMinutes;

  static const defaults = OrganizationSettings();

  factory OrganizationSettings.fromRows(Map<String, String> rows) {
    bool readBool(String key, bool fallback) {
      final value = rows[key];
      if (value == null) return fallback;
      return value == 'true';
    }

    int readInt(String key, int fallback) {
      final value = rows[key];
      if (value == null) return fallback;
      return int.tryParse(value) ?? fallback;
    }

    String readString(String key, String fallback) => rows[key] ?? fallback;

    return OrganizationSettings(
      sharedCashDrawer: readBool(OrgSettingKeys.sharedCashDrawer, false),
      requireManagerApprovalSharedDrawer: readBool(
        OrgSettingKeys.requireManagerApprovalSharedDrawer,
        false,
      ),
      blindDrawerClose: readBool(OrgSettingKeys.blindDrawerClose, false),
      requireOpenShiftForCash:
          readBool(OrgSettingKeys.requireOpenShiftForCash, true),
      cashVarianceToleranceMinor:
          readInt(OrgSettingKeys.cashVarianceToleranceMinor, 1000),
      discountMaxPercentCashierBp:
          readInt(OrgSettingKeys.discountMaxPercentCashierBp, 1000),
      discountMaxPercentManagerBp:
          readInt(OrgSettingKeys.discountMaxPercentManagerBp, 3000),
      stockCountAutoApproveLineValueMinor: readInt(
        OrgSettingKeys.stockCountAutoApproveLineValueMinor,
        0,
      ),
      stockCountAutoApproveSheetValueMinor: readInt(
        OrgSettingKeys.stockCountAutoApproveSheetValueMinor,
        0,
      ),
      stockCountAutoApproveMaxLines:
          readInt(OrgSettingKeys.stockCountAutoApproveMaxLines, 0),
      backupFrequency: readString(OrgSettingKeys.backupFrequency, 'daily'),
      backupTime: readString(OrgSettingKeys.backupTime, '02:00'),
      backupRetentionCount: readInt(OrgSettingKeys.backupRetentionCount, 30),
      backupEnabled: readBool(OrgSettingKeys.backupEnabled, true),
      backupDestination: readString(OrgSettingKeys.backupDestination, ''),
      backupEncryptionEnabled:
          readBool(OrgSettingKeys.backupEncryptionEnabled, false),
      idleLockMinutes: readInt(OrgSettingKeys.idleLockMinutes, 0),
    );
  }

  /// The discount cap that applies to a user, in basis points. Owners are
  /// exempt (100%); users who manage shifts use the manager cap.
  int discountCapBasisPoints({
    required bool isOwner,
    required bool managesShifts,
  }) {
    if (isOwner) return 10000;
    return managesShifts
        ? discountMaxPercentManagerBp
        : discountMaxPercentCashierBp;
  }
}
