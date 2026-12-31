import '../../../core/database/app_database.dart';

/// Stores the scheduled-backup passphrase in device-local app settings rather
/// than organization settings, so the secret is never synced or exported.
class BackupPassphraseStore {
  const BackupPassphraseStore();

  static String keyFor(String organizationId) =>
      'backup_passphrase:$organizationId';

  Future<String?> read(AppDatabase database, String organizationId) async {
    final value = await database.getSetting(keyFor(organizationId));
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }

  Future<bool> isConfigured(
    AppDatabase database,
    String organizationId,
  ) async =>
      await read(database, organizationId) != null;

  Future<void> write(
    AppDatabase database,
    String organizationId,
    String passphrase,
  ) =>
      database.setSetting(keyFor(organizationId), passphrase.trim());

  Future<void> clear(AppDatabase database, String organizationId) =>
      database.deleteSetting(keyFor(organizationId));
}
