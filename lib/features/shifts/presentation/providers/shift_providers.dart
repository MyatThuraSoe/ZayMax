import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/sync/providers/sync_providers.dart';
import '../../../../core/utils/result.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../settings/presentation/providers/organization_settings_providers.dart';
import '../../data/shift_repository_impl.dart';
import '../../domain/entities/shift_entities.dart';
import '../../domain/repositories/shift_repository.dart';

final shiftRepositoryProvider = Provider<ShiftRepository>((ref) {
  return ShiftRepositoryImpl(
    ref.watch(appDatabaseProvider),
    ref.watch(passwordHasherProvider),
  );
});

final openShiftProvider = StreamProvider((ref) {
  final session = ref.watch(sessionControllerProvider);
  final organizationId = session.business?.id;
  final branchId = session.branch?.id;
  final userId = session.user?.id;
  if (organizationId == null || branchId == null || userId == null) {
    return Stream.value(null);
  }
  final shared =
      ref.watch(organizationSettingsProvider).value?.sharedCashDrawer ?? false;
  return ref.watch(shiftRepositoryProvider).watchOpenShift(
        organizationId: organizationId,
        branchId: branchId,
        userId: userId,
        sharedCashDrawer: shared,
      );
});

final shiftBreakdownProvider = StreamProvider.family<ShiftBreakdown, String>(
  (ref, shiftId) {
    final organizationId = ref.watch(sessionControllerProvider).business?.id;
    if (organizationId == null) return Stream.value(ShiftBreakdown.empty);
    return ref.watch(shiftRepositoryProvider).watchBreakdown(
          organizationId: organizationId,
          shiftId: shiftId,
        );
  },
);

final shiftHistoryProvider = StreamProvider((ref) {
  final session = ref.watch(sessionControllerProvider);
  final organizationId = session.business?.id;
  final userId = session.user?.id;
  if (organizationId == null || userId == null) {
    return Stream.value(const <ShiftSummary>[]);
  }
  return ref.watch(shiftRepositoryProvider).watchShiftHistory(
        organizationId: organizationId,
        callerUserId: userId,
        branchId: session.branch?.id,
        limit: 100,
      );
});

class ShiftActions {
  ShiftActions(this._ref);

  final Ref _ref;

  Future<String> _deviceId() => _ref.read(deviceIdentityProvider).getOrCreate();

  Future<Result<ShiftSummary>> open({
    required int openingFloatMinor,
    String? notes,
    String? approverUsername,
    String? approverPassword,
  }) async {
    final session = _ref.read(sessionControllerProvider);
    final organizationId = session.business?.id;
    final branchId = session.branch?.id;
    final userId = session.user?.id;
    if (organizationId == null || branchId == null || userId == null) {
      return const FailureResult(
        PermissionFailure(
          'Select a business and branch before opening a shift.',
        ),
      );
    }
    return _ref.read(shiftRepositoryProvider).openShift(
          organizationId: organizationId,
          branchId: branchId,
          userId: userId,
          deviceId: await _deviceId(),
          openingFloatMinor: openingFloatMinor,
          notes: notes,
          approverUsername: approverUsername,
          approverPassword: approverPassword,
        );
  }

  Future<Result<void>> drawerOperation({
    required String shiftId,
    required DrawerOperationType type,
    required int amountMinor,
    String? note,
  }) async {
    final session = _ref.read(sessionControllerProvider);
    final organizationId = session.business?.id;
    final userId = session.user?.id;
    if (organizationId == null || userId == null) {
      return const FailureResult(
        PermissionFailure('Select a business before operating the drawer.'),
      );
    }
    return _ref.read(shiftRepositoryProvider).recordDrawerOperation(
          organizationId: organizationId,
          userId: userId,
          deviceId: await _deviceId(),
          shiftId: shiftId,
          type: type,
          amountMinor: amountMinor,
          note: note,
        );
  }

  Future<Result<ShiftSummary>> close({
    required String shiftId,
    required int countedCashMinor,
    String? notes,
  }) async {
    final session = _ref.read(sessionControllerProvider);
    final organizationId = session.business?.id;
    final userId = session.user?.id;
    if (organizationId == null || userId == null) {
      return const FailureResult(
        PermissionFailure('Select a business before closing a shift.'),
      );
    }
    return _ref.read(shiftRepositoryProvider).closeShift(
          organizationId: organizationId,
          userId: userId,
          deviceId: await _deviceId(),
          shiftId: shiftId,
          countedCashMinor: countedCashMinor,
          notes: notes,
        );
  }

  Future<Result<void>> forceClose({
    required String shiftId,
    required String reason,
  }) async {
    final session = _ref.read(sessionControllerProvider);
    final organizationId = session.business?.id;
    final userId = session.user?.id;
    if (organizationId == null || userId == null) {
      return const FailureResult(
        PermissionFailure('Select a business before closing a shift.'),
      );
    }
    return _ref.read(shiftRepositoryProvider).forceCloseShift(
          organizationId: organizationId,
          userId: userId,
          deviceId: await _deviceId(),
          shiftId: shiftId,
          reason: reason,
        );
  }
}

final shiftActionsProvider = Provider(ShiftActions.new);
