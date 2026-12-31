import '../../../../core/utils/result.dart';
import '../entities/organization_settings_entities.dart';

abstract interface class OrganizationSettingsRepository {
  Stream<OrganizationSettings> watch(String organizationId);

  Future<OrganizationSettings> read(String organizationId);

  Future<Result<void>> setBool({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String key,
    required bool value,
  });

  Future<Result<void>> setInt({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String key,
    required int value,
  });

  Future<Result<void>> setString({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String key,
    required String value,
  });
}
