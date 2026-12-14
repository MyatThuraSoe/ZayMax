import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database_maintenance_service.dart';

final databaseMaintenanceServiceProvider =
    Provider<DatabaseMaintenanceService>(
  (ref) => DatabaseMaintenanceService(),
);
