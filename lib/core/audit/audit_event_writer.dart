import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../database/app_database.dart';

/// Inserts structured audit rows. Call inside the same transaction as the
/// business operation being recorded.
class AuditEventWriter {
  AuditEventWriter(this._database);

  final AppDatabase _database;
  static const _uuid = Uuid();
  static final _detailKey = RegExp(r'^[a-z][a-zA-Z0-9_]{0,39}$');

  Future<void> record({
    required String organizationId,
    required String? branchId,
    required String actorUserId,
    required String action,
    required String entityType,
    required String entityId,
    String? referenceType,
    String? referenceId,
    required DateTime occurredAt,
    Map<String, Object?> details = const {},
  }) async {
    final safeDetails = <String, Object?>{};
    for (final entry in details.entries) {
      final value = entry.value;
      if (!_detailKey.hasMatch(entry.key) ||
          (value != null &&
              value is! num &&
              value is! bool &&
              (value is! String || value.length > 120))) {
        throw ArgumentError.value(
          entry.key,
          'details',
          'Audit details accept named numeric, boolean, or short text values.',
        );
      }
      safeDetails[entry.key] = value;
    }

    await _database.into(_database.auditEvents).insert(
          AuditEventsCompanion.insert(
            id: _uuid.v4(),
            organizationId: organizationId,
            branchId: Value(branchId),
            actorUserId: actorUserId,
            action: action,
            entityType: entityType,
            entityId: entityId,
            referenceType: Value(referenceType),
            referenceId: Value(referenceId),
            occurredAt: occurredAt,
            detailsJson: Value(jsonEncode(safeDetails)),
          ),
        );
  }
}
