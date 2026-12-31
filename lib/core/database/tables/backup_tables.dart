import 'package:drift/drift.dart';

import 'identity_tables.dart';

/// Device-local scheduler state for automatic database backups, keyed by
/// organization so each business tracks its own run history and next due time.
@DataClassName('BackupMetadataRow')
class BackupMetadata extends Table {
  TextColumn get organizationId => text().references(Organizations, #id)();
  DateTimeColumn get lastAttemptAt => dateTime().nullable()();
  DateTimeColumn get lastSuccessAt => dateTime().nullable()();
  TextColumn get lastError => text().nullable()();
  TextColumn get lastBackupPath => text().nullable()();
  DateTimeColumn get nextDueAt => dateTime().nullable()();
  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();

  @override
  Set<Column<Object>> get primaryKey => {organizationId};
}
