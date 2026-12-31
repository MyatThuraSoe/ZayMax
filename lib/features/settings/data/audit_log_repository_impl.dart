import 'package:drift/drift.dart';

import '../../../core/audit/audit_event_writer.dart';
import '../../../core/database/app_database.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/utils/result.dart';
import '../domain/entities/audit_log_entities.dart';

class AuditLogRepositoryImpl {
  AuditLogRepositoryImpl(this._database);

  final AppDatabase _database;

  Future<int> countOlderThan({
    required String organizationId,
    required int days,
  }) async {
    if (days < 1) throw ArgumentError.value(days, 'days');
    final countExpression = _database.auditEvents.id.count();
    final row = await (_database.selectOnly(_database.auditEvents)
          ..addColumns([countExpression])
          ..where(
            _database.auditEvents.organizationId.equals(organizationId) &
                _database.auditEvents.occurredAt.isSmallerThanValue(
                  DateTime.now().subtract(Duration(days: days)),
                ),
          ))
        .getSingle();
    return row.read(countExpression) ?? 0;
  }

  Stream<List<AuditLogEntry>> watch({
    required String organizationId,
    String? userId,
    String? action,
    String? entityType,
    DateTime? from,
    DateTime? through,
    int limit = 50,
    int offset = 0,
  }) {
    if (limit < 1 || limit > 100 || offset < 0) {
      throw ArgumentError('Audit log page size or offset is invalid.');
    }
    final query = _database.select(_database.auditEvents).join([
      innerJoin(
        _database.users,
        _database.users.id.equalsExp(_database.auditEvents.actorUserId),
      ),
    ])
      ..where(_database.auditEvents.organizationId.equals(organizationId))
      ..orderBy([OrderingTerm.desc(_database.auditEvents.occurredAt)])
      ..limit(limit, offset: offset);
    if (userId != null && userId.isNotEmpty) {
      query.where(_database.auditEvents.actorUserId.equals(userId));
    }
    if (action != null && action.isNotEmpty) {
      query.where(_database.auditEvents.action.contains(action));
    }
    if (entityType != null && entityType.isNotEmpty) {
      query.where(_database.auditEvents.entityType.contains(entityType));
    }
    if (from != null) {
      query.where(_database.auditEvents.occurredAt.isBiggerOrEqualValue(from));
    }
    if (through != null) {
      query.where(_database.auditEvents.occurredAt.isSmallerThanValue(through));
    }
    return query.watch().map(
          (rows) => [
            for (final row in rows)
              AuditLogEntry(
                id: row.readTable(_database.auditEvents).id,
                actorUserId: row.readTable(_database.auditEvents).actorUserId,
                actorName: row.readTable(_database.users).displayName,
                action: row.readTable(_database.auditEvents).action,
                entityType: row.readTable(_database.auditEvents).entityType,
                entityId: row.readTable(_database.auditEvents).entityId,
                occurredAt: row.readTable(_database.auditEvents).occurredAt,
                detailsJson: row.readTable(_database.auditEvents).detailsJson,
                branchId: row.readTable(_database.auditEvents).branchId,
                referenceType:
                    row.readTable(_database.auditEvents).referenceType,
                referenceId: row.readTable(_database.auditEvents).referenceId,
              ),
          ],
        );
  }

  Future<Result<int>> purgeOlderThan({
    required String organizationId,
    required String ownerUserId,
    required int days,
  }) async {
    if (days < 1) {
      return const FailureResult(
        ValidationFailure('Choose at least one retention day.'),
      );
    }
    try {
      final owner = await (_database.select(_database.memberships)
            ..where(
              (row) =>
                  row.organizationId.equals(organizationId) &
                  row.userId.equals(ownerUserId) &
                  row.status.equals('active') &
                  row.isOwner.equals(true) &
                  row.deletedAt.isNull(),
            ))
          .getSingleOrNull();
      if (owner == null) {
        return const FailureResult(
          PermissionFailure('Only the business owner can purge audit logs.'),
        );
      }
      final cutoff = DateTime.now().subtract(Duration(days: days));
      return await _database.transaction(() async {
        final countExpression = _database.auditEvents.id.count();
        final countRow = await (_database.selectOnly(_database.auditEvents)
              ..addColumns([countExpression])
              ..where(
                _database.auditEvents.organizationId.equals(organizationId) &
                    _database.auditEvents.occurredAt.isSmallerThanValue(cutoff),
              ))
            .getSingle();
        final count = countRow.read(countExpression) ?? 0;
        await _database.customStatement(
          'DROP TRIGGER IF EXISTS audit_events_no_delete',
        );
        await (_database.delete(_database.auditEvents)
              ..where(
                (row) =>
                    row.organizationId.equals(organizationId) &
                    row.occurredAt.isSmallerThanValue(cutoff),
              ))
            .go();
        await _database.customStatement('''
CREATE TRIGGER audit_events_no_delete
BEFORE DELETE ON audit_events
BEGIN
  SELECT RAISE(ABORT, 'audit events are append-only');
END
''');
        await AuditEventWriter(_database).record(
          organizationId: organizationId,
          branchId: null,
          actorUserId: ownerUserId,
          action: 'AUDIT_LOG_PURGE',
          entityType: 'audit_log',
          entityId: organizationId,
          occurredAt: DateTime.now(),
          details: {'deleted_count': count, 'retention_days': days},
        );
        return Success(count);
      });
    } catch (error, stack) {
      AppLogger.error(
        'Audit log purge failed',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(
        DatabaseFailure('Could not purge the audit logs.'),
      );
    }
  }
}
