import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../../core/audit/audit_event_writer.dart';
import '../../../core/database/app_database.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/permissions/permission_check.dart';
import '../../../core/permissions/permissions.dart';
import '../../../core/sync/data/device_identity.dart';
import '../../../core/utils/result.dart';
import 'database_maintenance_service.dart';

enum DataImportMode { merge, replace }

@immutable
class DataExportEnvelope {
  const DataExportEnvelope({
    required this.formatVersion,
    required this.exportedAt,
    required this.organizationId,
    required this.deviceId,
    required this.entityCounts,
    required this.entities,
  });

  factory DataExportEnvelope.fromJson(Map<String, dynamic> json) {
    final formatVersion = json['formatVersion'];
    if (formatVersion is! int || formatVersion != currentFormatVersion) {
      throw const FormatException(
        'Unsupported ZayMax backup format version.',
      );
    }
    final organizationId = json['organizationId'];
    if (organizationId is! String || organizationId.trim().isEmpty) {
      throw const FormatException('Backup is missing its organization id.');
    }
    final exportedAtRaw = json['exportedAt'];
    final exportedAt =
        exportedAtRaw is String ? DateTime.tryParse(exportedAtRaw) : null;
    if (exportedAt == null) {
      throw const FormatException('Backup is missing a valid export date.');
    }
    final entitiesRaw = json['entities'];
    if (entitiesRaw is! Map) {
      throw const FormatException('Backup is missing its entity data.');
    }
    final entities = <String, List<Map<String, Object?>>>{};
    final entityCounts = <String, int>{};
    final declaredCounts = json['entityCounts'];
    for (final entry in entitiesRaw.entries) {
      final table = entry.key;
      if (table is! String || !_specsByName.containsKey(table)) continue;
      final rowsRaw = entry.value;
      if (rowsRaw is! List) {
        throw FormatException('Backup table "$table" is not a list.');
      }
      final rows = <Map<String, Object?>>[];
      for (final rowRaw in rowsRaw) {
        if (rowRaw is! Map) {
          throw FormatException('Backup table "$table" has an invalid row.');
        }
        rows.add({
          for (final cell in rowRaw.entries)
            if (cell.key is String) cell.key as String: cell.value,
        });
      }
      entities[table] = rows;
      entityCounts[table] = rows.length;
      if (declaredCounts is Map &&
          declaredCounts[table] is int &&
          declaredCounts[table] != rows.length) {
        throw FormatException(
          'Backup row count for "$table" does not match its entities.',
        );
      }
    }
    final deviceIdRaw = json['deviceId'];
    return DataExportEnvelope(
      formatVersion: formatVersion,
      exportedAt: exportedAt,
      organizationId: organizationId,
      deviceId: deviceIdRaw is String ? deviceIdRaw : '',
      entityCounts: entityCounts,
      entities: entities,
    );
  }

  static const int currentFormatVersion = 1;
  final int formatVersion;
  final DateTime exportedAt;
  final String organizationId;
  final String deviceId;
  final Map<String, int> entityCounts;
  final Map<String, List<Map<String, Object?>>> entities;

  int get totalRows =>
      entityCounts.values.fold<int>(0, (sum, count) => sum + count);

  Map<String, dynamic> toJson() => {
        'formatVersion': formatVersion,
        'exportedAt': exportedAt.toUtc().toIso8601String(),
        'organizationId': organizationId,
        'deviceId': deviceId,
        'entityCounts': entityCounts,
        'entities': {
          for (final spec in _tableSpecs)
            if (entities[spec.name] != null) spec.name: entities[spec.name],
        },
      };
}

@immutable
class DataImportResult {
  const DataImportResult({
    required this.mode,
    required this.appliedCounts,
    required this.skippedCounts,
    required this.totalApplied,
    required this.totalSkipped,
    this.safetyBackupPath,
  });

  final DataImportMode mode;
  final Map<String, int> appliedCounts;
  final Map<String, int> skippedCounts;
  final int totalApplied;
  final int totalSkipped;
  final String? safetyBackupPath;
}

class _TableSpec {
  const _TableSpec(
    this.name, {
    this.scopeWhere = 'organization_id = ?',
    this.scopeArgs = 1,
    this.primaryKey = const ['id'],
    this.preserveOnReplace = false,
    this.identity = false,
  });

  final String name;
  final String scopeWhere;
  final int scopeArgs;
  final List<String> primaryKey;
  final bool preserveOnReplace;
  final bool identity;
}

const List<_TableSpec> _tableSpecs = [
  _TableSpec(
    'organizations',
    scopeWhere: 'id = ?',
    preserveOnReplace: true,
    identity: true,
  ),
  _TableSpec('permissions',
      scopeWhere: '1 = 1',
      scopeArgs: 0,
      primaryKey: ['code'],
      preserveOnReplace: true,
      identity: true,
    ),
  _TableSpec(
    'users',
    scopeWhere:
        'id IN (SELECT user_id FROM memberships WHERE organization_id = ?) '
        'OR id IN (SELECT owner_user_id FROM organizations WHERE id = ?)',
    scopeArgs: 2,
    preserveOnReplace: true,
    identity: true,
  ),
  _TableSpec('branches', preserveOnReplace: true, identity: true),
  _TableSpec('memberships', preserveOnReplace: true, identity: true),
  _TableSpec('roles', preserveOnReplace: true, identity: true),
  _TableSpec(
    'role_permissions',
    scopeWhere: 'role_id IN (SELECT id FROM roles WHERE organization_id = ?)',
    primaryKey: ['role_id', 'permission_code'],
    preserveOnReplace: true,
    identity: true,
  ),
  _TableSpec(
    'member_roles',
    scopeWhere:
        'membership_id IN (SELECT id FROM memberships WHERE organization_id = ?)',
    primaryKey: ['membership_id', 'role_id'],
    preserveOnReplace: true,
    identity: true,
  ),
  _TableSpec(
    'member_branches',
    scopeWhere:
        'membership_id IN (SELECT id FROM memberships WHERE organization_id = ?)',
    primaryKey: ['membership_id', 'branch_id'],
    preserveOnReplace: true,
    identity: true,
  ),
  _TableSpec('organization_settings', primaryKey: ['organization_id', 'key']),
  _TableSpec('cash_shifts'),
  _TableSpec('drawer_operations'),
  _TableSpec('categories'),
  _TableSpec('brands'),
  _TableSpec('units'),
  _TableSpec('products'),
  _TableSpec('product_variants'),
  _TableSpec('barcodes'),
  _TableSpec('product_price_changes'),
  _TableSpec('price_histories'),
  _TableSpec('promotions'),
  _TableSpec(
    'promotion_tiers',
    scopeWhere:
        'promotion_id IN (SELECT id FROM promotions WHERE organization_id = ?)',
  ),
  _TableSpec('price_lists'),
  _TableSpec('price_list_items'),
  _TableSpec('customers'),
  _TableSpec('suppliers'),
  _TableSpec('inventory_levels'),
  _TableSpec('stock_movements'),
  _TableSpec('stock_adjustments'),
  _TableSpec(
    'stock_adjustment_items',
    scopeWhere:
        'adjustment_id IN (SELECT id FROM stock_adjustments WHERE organization_id = ?)',
  ),
  _TableSpec('stock_transfers'),
  _TableSpec(
    'stock_transfer_items',
    scopeWhere:
        'transfer_id IN (SELECT id FROM stock_transfers WHERE organization_id = ?)',
  ),
  _TableSpec('stock_count_sheets'),
  _TableSpec(
    'stock_count_lines',
    scopeWhere:
        'sheet_id IN (SELECT id FROM stock_count_sheets WHERE organization_id = ?)',
  ),
  _TableSpec('sales'),
  _TableSpec(
    'sale_items',
    scopeWhere: 'sale_id IN (SELECT id FROM sales WHERE organization_id = ?)',
  ),
  _TableSpec(
    'sale_payments',
    scopeWhere: 'sale_id IN (SELECT id FROM sales WHERE organization_id = ?)',
  ),
  _TableSpec(
    'sale_discounts',
    scopeWhere: 'sale_id IN (SELECT id FROM sales WHERE organization_id = ?)',
  ),
  _TableSpec('purchases'),
  _TableSpec(
    'purchase_items',
    scopeWhere:
        'purchase_id IN (SELECT id FROM purchases WHERE organization_id = ?)',
  ),
  _TableSpec(
    'purchase_payments',
    scopeWhere:
        'purchase_id IN (SELECT id FROM purchases WHERE organization_id = ?)',
  ),
  _TableSpec('purchase_receipt_events'),
  _TableSpec('supplier_returns'),
  _TableSpec(
    'supplier_return_items',
    scopeWhere:
        'supplier_return_id IN (SELECT id FROM supplier_returns WHERE organization_id = ?)',
  ),
  _TableSpec('sale_returns'),
  _TableSpec(
    'sale_return_items',
    scopeWhere:
        'sale_return_id IN (SELECT id FROM sale_returns WHERE organization_id = ?)',
  ),
  _TableSpec(
    'refunds',
    scopeWhere:
        'sale_return_id IN (SELECT id FROM sale_returns WHERE organization_id = ?)',
  ),
  _TableSpec('customer_transactions'),
  _TableSpec('orders'),
  _TableSpec(
    'order_items',
    scopeWhere: 'order_id IN (SELECT id FROM orders WHERE organization_id = ?)',
  ),
  _TableSpec('deliveries'),
  _TableSpec(
    'delivery_items',
    scopeWhere:
        'delivery_id IN (SELECT id FROM deliveries WHERE organization_id = ?)',
  ),
  _TableSpec('expense_categories'),
  _TableSpec('expenses'),
  _TableSpec('financial_transactions'),
  _TableSpec('accounting_accounts'),
  _TableSpec('accounting_journal_entries'),
  _TableSpec('monthly_accounting_closures'),
  _TableSpec('audit_events', preserveOnReplace: true),
];

final Map<String, _TableSpec> _specsByName = {
  for (final spec in _tableSpecs) spec.name: spec,
};

/// Exports and imports organisation data as a human-readable JSON envelope.
class DataTransferService {
  DataTransferService(
    this._database, {
    DatabaseMaintenanceService? maintenanceService,
    DateTime Function()? clock,
  })  : _maintenance = maintenanceService,
        _clock = clock ?? DateTime.now;

  final AppDatabase _database;
  final DatabaseMaintenanceService? _maintenance;
  final DateTime Function() _clock;
  final Uuid _uuid = const Uuid();

  DatabaseMaintenanceService get _maintenanceService =>
      _maintenance ?? DatabaseMaintenanceService();

  /// Builds an envelope from the live database.
  Future<DataExportEnvelope> buildExport(String organizationId) async {
    final deviceId = await DeviceIdentityService(_database).getOrCreate();
    final entities = <String, List<Map<String, Object?>>>{};
    final counts = <String, int>{};
    for (final spec in _tableSpecs) {
      final variables = List<Variable<Object>>.generate(
        spec.scopeArgs,
        (_) => Variable.withString(organizationId),
      );
      final rows = await _database
          .customSelect(
            'SELECT * FROM "${spec.name}" WHERE ${spec.scopeWhere}',
            variables: variables,
          )
          .get();
      final encoded = <Map<String, Object?>>[];
      for (final row in rows) {
        encoded.add(Map<String, Object?>.from(row.data));
      }
      entities[spec.name] = encoded;
      counts[spec.name] = encoded.length;
    }
    return DataExportEnvelope(
      formatVersion: DataExportEnvelope.currentFormatVersion,
      exportedAt: _clock().toUtc(),
      organizationId: organizationId,
      deviceId: deviceId,
      entityCounts: counts,
      entities: entities,
    );
  }

  Future<String> exportToFile({
    required String organizationId,
    required String destinationPath,
  }) async {
    final envelope = await buildExport(organizationId);
    final file = File(destinationPath);
    await file.parent.create(recursive: true);
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert(envelope.toJson()),
      flush: true,
    );
    return file.path;
  }

  Future<DataExportEnvelope> readFile(String sourcePath) async {
    final file = File(sourcePath);
    if (!await file.exists()) {
      throw const FormatException('Backup file does not exist.');
    }
    final decoded = jsonDecode(await file.readAsString());
    if (decoded is! Map) {
      throw const FormatException('Backup file is not a JSON object.');
    }
    return DataExportEnvelope.fromJson(Map<String, dynamic>.from(decoded));
  }

  Future<Result<DataImportResult>> importEnvelope({
    required String organizationId,
    required String userId,
    required DataExportEnvelope envelope,
    required DataImportMode mode,
    String? safetyBackupPath,
  }) async {
    try {
      if (!await PermissionCheck(_database).has(
        userId: userId,
        organizationId: organizationId,
        permissionCode: ZxPermission.manageSettings.code,
      )) {
        return const FailureResult(
          PermissionFailure('You are not allowed to import data.'),
        );
      }
      String? safetyPath = safetyBackupPath;
      if (mode == DataImportMode.replace && safetyPath == null) {
        safetyPath = await _maintenanceService.createSafetyBackup(
          _database,
          prefix: 'pre-import',
        );
      }
      final result = await _database.transaction<DataImportResult>(() async {
        final applied = <String, int>{};
        final skipped = <String, int>{};
        final tableColumns = <String, Set<String>>{};
        Future<Set<String>> columnsFor(String table) async {
          final cached = tableColumns[table];
          if (cached != null) return cached;
          final rows = await _database
              .customSelect(
                'PRAGMA table_info("$table")',
              )
              .get();
          final columns = {
            for (final row in rows) row.read<String>('name'),
          };
          tableColumns[table] = columns;
          return columns;
        }

        if (mode == DataImportMode.replace) {
          for (final spec in _tableSpecs.reversed) {
            if (spec.preserveOnReplace) continue;
            await _database.customStatement(
              'DELETE FROM "${spec.name}" WHERE ${spec.scopeWhere}',
              List<Object?>.generate(spec.scopeArgs, (_) => organizationId),
            );
          }
        }

        for (final spec in _tableSpecs) {
          final incomingRows = envelope.entities[spec.name] ?? const [];
          if (incomingRows.isEmpty) continue;
          if (spec.name == 'organizations') {
            skipped[spec.name] = incomingRows.length;
            continue;
          }
          final columns = await columnsFor(spec.name);
          var appliedCount = 0;
          var skippedCount = 0;
          for (final rawRow in incomingRows) {
            final row = _normaliseRow(
              rawRow,
              columns: columns,
              spec: spec,
              sourceOrganizationId: envelope.organizationId,
              targetOrganizationId: organizationId,
            );
            if (row.isEmpty) {
              skippedCount++;
              continue;
            }
            final primaryKey = {
              for (final column in spec.primaryKey)
                column: row.containsKey(column) ? row[column] : rawRow[column],
            };
            if (primaryKey.values.any((value) => value == null)) {
              skippedCount++;
              continue;
            }
            final existing = await _selectByPrimaryKey(spec, primaryKey);
            if (existing == null) {
              try {
                await _insertRow(spec.name, row);
                appliedCount++;
              } catch (error) {
                final uniqueConflict =
                    '$error'.toUpperCase().contains('UNIQUE');
                if (mode == DataImportMode.merge &&
                    (spec.identity || uniqueConflict)) {
                  skippedCount++;
                  continue;
                }
                rethrow;
              }
              continue;
            }
            if (spec.identity || !_shouldReplaceExisting(existing, row, spec)) {
              skippedCount++;
              continue;
            }
            final assignments = row.keys
                .where((column) => !spec.primaryKey.contains(column))
                .toList();
            if (assignments.isEmpty) {
              skippedCount++;
              continue;
            }
            final setClause = assignments.map((c) => '"$c" = ?').join(', ');
            final values = <Object?>[
              for (final column in assignments) _sqlValue(row[column]),
              for (final column in spec.primaryKey)
                _sqlValue(primaryKey[column]),
            ];
            await _database.customStatement(
              'UPDATE "${spec.name}" SET $setClause '
              'WHERE ${spec.primaryKey.map((c) => '"$c" = ?').join(' AND ')}',
              values,
            );
            appliedCount++;
          }
          applied[spec.name] = appliedCount;
          skipped[spec.name] = skippedCount;
        }

        final integrityRows = await _database
            .customSelect(
              'PRAGMA foreign_key_check',
            )
            .get();
        if (integrityRows.isNotEmpty) {
          throw StateError(
            'Import integrity check failed: ${integrityRows.length} orphan rows.',
          );
        }
        final totalApplied =
            applied.values.fold<int>(0, (sum, count) => sum + count);
        final totalSkipped =
            skipped.values.fold<int>(0, (sum, count) => sum + count);
        await AuditEventWriter(_database).record(
          organizationId: organizationId,
          branchId: null,
          actorUserId: userId,
          action: 'DATA_IMPORTED',
          entityType: 'data_import',
          entityId: _uuid.v4(),
          referenceType: 'json_import',
          referenceId: envelope.organizationId,
          occurredAt: _clock(),
          details: {
            'mode': mode == DataImportMode.merge ? 'merge' : 'replace',
            'imported': totalApplied,
            'skipped': totalSkipped,
          },
        );
        return DataImportResult(
          mode: mode,
          appliedCounts: applied,
          skippedCounts: skipped,
          totalApplied: totalApplied,
          totalSkipped: totalSkipped,
          safetyBackupPath: safetyPath,
        );
      });
      return Success(result);
    } on FormatException catch (error) {
      return FailureResult(ValidationFailure(error.message));
    } on StateError catch (error) {
      return FailureResult(ValidationFailure(error.message));
    } catch (error, stackTrace) {
      AppLogger.error('Data import failed',
          error: error, stackTrace: stackTrace,
        );
      return FailureResult(
        DatabaseFailure('Could not import the backup: $error'),
      );
    }
  }

  Map<String, Object?> _normaliseRow(
    Map<String, Object?> rawRow, {
    required Set<String> columns,
    required _TableSpec spec,
    required String sourceOrganizationId,
    required String targetOrganizationId,
  }) {
    final row = <String, Object?>{};
    for (final entry in rawRow.entries) {
      if (!columns.contains(entry.key)) continue;
      row[entry.key] = entry.value;
    }
    if (row.containsKey('organization_id') &&
        row['organization_id'] == sourceOrganizationId &&
        sourceOrganizationId != targetOrganizationId) {
      row['organization_id'] = targetOrganizationId;
    }
    if (row.containsKey('organization_id') &&
        row['organization_id'] == null &&
        columns.contains('organization_id')) {
      row['organization_id'] = targetOrganizationId;
    }
    if (spec.name == 'organization_settings' &&
        row['organization_id'] == sourceOrganizationId) {
      row['organization_id'] = targetOrganizationId;
    }
    return row;
  }

  bool _shouldReplaceExisting(
    Map<String, Object?> existing,
    Map<String, Object?> incoming,
    _TableSpec spec,
  ) {
    final hasVersion =
        incoming.containsKey('version') && existing.containsKey('version');
    final hasUpdatedAt = incoming.containsKey('updated_at') &&
        existing.containsKey('updated_at');
    if (!hasVersion && !hasUpdatedAt) return false;
    if (hasVersion) {
      final comparison =
          _compareScalar(incoming['version'], existing['version']);
      if (comparison != 0) return comparison > 0;
    }
    if (hasUpdatedAt) {
      return _compareTimestamp(incoming['updated_at'], existing['updated_at']) >
          0;
    }
    return false;
  }

  int _compareTimestamp(Object? a, Object? b) {
    final left = _timestampValue(a);
    final right = _timestampValue(b);
    return left.compareTo(right);
  }

  int _timestampValue(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) {
      final parsed = DateTime.tryParse(value);
      if (parsed != null) return parsed.microsecondsSinceEpoch;
      return int.tryParse(value) ?? 0;
    }
    return 0;
  }

  int _compareScalar(Object? a, Object? b) {
    if (a is num && b is num) return a.compareTo(b);
    return '${a ?? ''}'.compareTo('${b ?? ''}');
  }

  Future<Map<String, Object?>?> _selectByPrimaryKey(
    _TableSpec spec,
    Map<String, Object?> primaryKey,
  ) async {
    final where = spec.primaryKey.map((c) => '"$c" = ?').join(' AND ');
    final rows = await _database.customSelect(
      'SELECT * FROM "${spec.name}" WHERE $where LIMIT 1',
      variables: [
        for (final column in spec.primaryKey) _variableFor(primaryKey[column]),
      ],
    ).get();
    if (rows.isEmpty) return null;
    return Map<String, Object?>.from(rows.first.data);
  }

  Future<void> _insertRow(String table, Map<String, Object?> row) async {
    final columns = row.keys.toList();
    final placeholders = List.filled(columns.length, '?').join(', ');
    final quoted = columns.map((c) => '"$c"').join(', ');
    await _database.customStatement(
      'INSERT INTO "$table" ($quoted) VALUES ($placeholders)',
      [for (final column in columns) _sqlValue(row[column])],
    );
  }

  Object? _sqlValue(Object? value) {
    if (value is bool) return value ? 1 : 0;
    if (value is List<int>) return Uint8List.fromList(value);
    return value;
  }

  Variable<Object> _variableFor(Object? value) {
    if (value == null) return const Variable<Object>(null);
    if (value is num || value is String || value is bool) {
      return Variable<Object>(value);
    }
    if (value is List<int>) return Variable<Object>(Uint8List.fromList(value));
    throw FormatException('Unsupported backup value: ${value.runtimeType}');
  }
}

/// Returns the default JSON export filename for [date].
String defaultJsonBackupFileName(DateTime date) {
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return 'zaymax-backup-${date.year}-$month-$day.json';
}

/// Convenience helper used by tests and services that only need the path.
String jsonBackupPath(String directory, DateTime date) =>
    p.join(directory, defaultJsonBackupFileName(date));
