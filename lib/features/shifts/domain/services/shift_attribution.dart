import 'package:drift/drift.dart';

import '../../../../core/database/app_database.dart';
import '../../../settings/data/organization_settings_repository_impl.dart';

/// Resolves which open shift a financial write belongs to. Called inside the
/// business transaction so the stamp reflects the shift open at write time.
class ShiftAttribution {
  ShiftAttribution(this._database);

  final AppDatabase _database;

  Future<String?> openShiftIdFor({
    required String organizationId,
    required String branchId,
    required String userId,
    DateTime? at,
  }) async {
    final settings = await OrganizationSettingsRepositoryImpl(_database)
        .read(organizationId);
    final moment = at ?? DateTime.now();
    final query = _database.select(_database.cashShifts)
      ..where(
        (row) =>
            row.organizationId.equals(organizationId) &
            row.branchId.equals(branchId) &
            row.status.equals('open') &
            row.deletedAt.isNull() &
            row.openedAt.isSmallerOrEqualValue(moment),
      )
      ..limit(1);
    if (!settings.sharedCashDrawer) {
      query.where((row) => row.cashierId.equals(userId));
    }
    final shift = await query.getSingleOrNull();
    return shift?.id;
  }
}
