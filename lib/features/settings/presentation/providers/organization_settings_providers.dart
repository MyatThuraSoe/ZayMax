import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/sync/providers/sync_providers.dart';
import '../../../../core/utils/result.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../data/organization_settings_repository_impl.dart';
import '../../domain/entities/organization_settings_entities.dart';
import '../../domain/repositories/organization_settings_repository.dart';

final organizationSettingsRepositoryProvider =
    Provider<OrganizationSettingsRepository>((ref) {
  return OrganizationSettingsRepositoryImpl(ref.watch(appDatabaseProvider));
});

final organizationSettingsProvider =
    StreamProvider<OrganizationSettings>((ref) {
  final organizationId = ref.watch(sessionControllerProvider).business?.id;
  if (organizationId == null) {
    return Stream.value(OrganizationSettings.defaults);
  }
  return ref
      .watch(organizationSettingsRepositoryProvider)
      .watch(organizationId);
});

class OrganizationSettingsActions {
  OrganizationSettingsActions(this._ref);

  final Ref _ref;

  Future<Result<void>> setBool(String key, bool value) =>
      _write((deviceId, organizationId, userId) {
        return _ref.read(organizationSettingsRepositoryProvider).setBool(
              organizationId: organizationId,
              userId: userId,
              deviceId: deviceId,
              key: key,
              value: value,
            );
      });

  Future<Result<void>> setInt(String key, int value) =>
      _write((deviceId, organizationId, userId) {
        return _ref.read(organizationSettingsRepositoryProvider).setInt(
              organizationId: organizationId,
              userId: userId,
              deviceId: deviceId,
              key: key,
              value: value,
            );
      });

  Future<Result<void>> setString(String key, String value) =>
      _write((deviceId, organizationId, userId) {
        return _ref.read(organizationSettingsRepositoryProvider).setString(
              organizationId: organizationId,
              userId: userId,
              deviceId: deviceId,
              key: key,
              value: value,
            );
      });

  Future<Result<void>> _write(
    Future<Result<void>> Function(
      String deviceId,
      String organizationId,
      String userId,
    ) operation,
  ) async {
    final session = _ref.read(sessionControllerProvider);
    final organizationId = session.business?.id;
    final userId = session.user?.id;
    if (organizationId == null ||
        userId == null ||
        !session.can(ZxPermission.manageSettings.code)) {
      return const FailureResult(
        PermissionFailure('You are not allowed to manage settings.'),
      );
    }
    final deviceId = await _ref.read(deviceIdentityProvider).getOrCreate();
    return operation(deviceId, organizationId, userId);
  }
}

final organizationSettingsActionsProvider =
    Provider(OrganizationSettingsActions.new);
