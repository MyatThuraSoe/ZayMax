import 'package:uuid/uuid.dart';

import '../../constants/app_constants.dart';
import '../../database/app_database.dart';

class DeviceIdentityService {
  DeviceIdentityService(this._database);

  final AppDatabase _database;
  final Uuid _uuid = const Uuid();

  Future<String> getOrCreate() async {
    final existing = await _database.getSetting(AppConstants.deviceId);
    if (existing != null && existing.trim().isNotEmpty) return existing;
    final deviceId = _uuid.v4();
    await _database.setSetting(AppConstants.deviceId, deviceId);
    return deviceId;
  }
}
