import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/audit/audit_event_writer.dart';
import '../../../core/database/app_database.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/permissions/branch_access.dart';
import '../../../core/permissions/permission_check.dart';
import '../../../core/permissions/permissions.dart';
import '../../../core/sync/data/sync_outbox_repository_impl.dart';
import '../../../core/sync/data/sync_outbox_writer.dart';
import '../../../core/sync/domain/sync_entities.dart';
import '../../../core/utils/result.dart';
import '../../settings/data/organization_settings_repository_impl.dart';
import '../../settings/domain/entities/organization_settings_entities.dart';
import '../domain/entities/stock_count_entities.dart';
import '../domain/repositories/stock_count_repository.dart';
import '../domain/services/abc_classification.dart';

class StockCountRepositoryImpl implements StockCountRepository {
  StockCountRepositoryImpl(this._database);

  final AppDatabase _database;
  final Uuid _uuid = const Uuid();

  BranchAccess get _branchAccess => BranchAccess(_database);
  SyncOutboxWriter get _syncOutbox =>
      SyncOutboxWriter(SyncOutboxRepositoryImpl(_database));

  static const _sheetSelectSql = '''
SELECT s.id, s.organization_id, s.branch_id, s.status, s.scope_type,
       s.scope_value, s.scope_description, s.created_by, s.submitted_by,
       s.approved_by, s.reject_reason, s.submitted_at, s.approved_at,
       s.rejected_at, s.created_at, s.updated_at, s.version,
       b.name AS branch_name,
       cu.display_name AS created_by_name,
       su.display_name AS submitted_by_name,
       au.display_name AS approved_by_name,
       (SELECT COUNT(*) FROM stock_count_lines l WHERE l.sheet_id = s.id)
         AS line_count,
       (SELECT COUNT(*) FROM stock_count_lines l
         WHERE l.sheet_id = s.id AND l.counted_qty IS NOT NULL)
         AS counted_line_count,
       (SELECT COUNT(*) FROM stock_count_lines l
         WHERE l.sheet_id = s.id AND l.counted_qty IS NOT NULL
           AND l.counted_qty != l.system_qty_snapshot)
         AS differing_line_count,
       (SELECT COALESCE(SUM(
          ABS(l.counted_qty - l.system_qty_snapshot) *
          l.unit_cost_minor_snapshot), 0)
         FROM stock_count_lines l
         WHERE l.sheet_id = s.id AND l.counted_qty IS NOT NULL)
         AS total_variance_value_minor
FROM stock_count_sheets s
INNER JOIN branches b ON b.id = s.branch_id
LEFT JOIN users cu ON cu.id = s.created_by
LEFT JOIN users su ON su.id = s.submitted_by
LEFT JOIN users au ON au.id = s.approved_by
WHERE s.organization_id = ? AND s.deleted_at IS NULL''';

  @override
  Stream<List<StockCountSheetSummary>> watchSheets({
    required String organizationId,
    String? branchId,
  }) {
    final sql = StringBuffer(_sheetSelectSql);
    final variables = <Variable<Object>>[
      Variable.withString(organizationId),
    ];
    if (branchId != null) {
      sql.write(' AND s.branch_id = ?');
      variables.add(Variable.withString(branchId));
    }
    sql.write(' ORDER BY s.created_at DESC');
    return _database
        .customSelect(
          sql.toString(),
          variables: variables,
          readsFrom: {
            _database.stockCountSheets,
            _database.stockCountLines,
            _database.branches,
            _database.users,
          },
        )
        .watch()
        .map((rows) => [for (final row in rows) _mapSummaryRow(row)]);
  }

  @override
  Stream<StockCountSheetDetail?> watchSheetDetail({
    required String organizationId,
    required String sheetId,
  }) {
    const sql = '''
SELECT s.id, s.organization_id, s.branch_id, s.status, s.scope_type,
       s.scope_value, s.scope_description, s.created_by, s.submitted_by,
       s.approved_by, s.reject_reason, s.submitted_at, s.approved_at,
       s.rejected_at, s.created_at, s.updated_at, s.version,
       b.name AS branch_name,
       cu.display_name AS created_by_name,
       su.display_name AS submitted_by_name,
       au.display_name AS approved_by_name,
       l.id AS line_id, l.variant_id, l.system_qty_snapshot, l.counted_qty,
       l.unit_cost_minor_snapshot, l.abc_class,
       p.name AS product_name, v.name AS variant_name, v.sku AS sku
FROM stock_count_sheets s
INNER JOIN branches b ON b.id = s.branch_id
LEFT JOIN users cu ON cu.id = s.created_by
LEFT JOIN users su ON su.id = s.submitted_by
LEFT JOIN users au ON au.id = s.approved_by
LEFT JOIN stock_count_lines l ON l.sheet_id = s.id
LEFT JOIN product_variants v ON v.id = l.variant_id
LEFT JOIN products p ON p.id = v.product_id
WHERE s.id = ? AND s.organization_id = ? AND s.deleted_at IS NULL
ORDER BY p.name COLLATE NOCASE, v.sku COLLATE NOCASE''';
    return _database
        .customSelect(
          sql,
          variables: [
            Variable.withString(sheetId),
            Variable.withString(organizationId),
          ],
          readsFrom: {
            _database.stockCountSheets,
            _database.stockCountLines,
            _database.productVariants,
            _database.products,
            _database.branches,
            _database.users,
          },
        )
        .watch()
        .map((rows) {
          if (rows.isEmpty) return null;
          final first = rows.first;
          final lines = <StockCountLineDetail>[];
          for (final row in rows) {
            final lineId = row.read<String?>('line_id');
            if (lineId == null) continue;
            lines.add(
              StockCountLineDetail(
                id: lineId,
                variantId: row.read<String>('variant_id'),
                productName: row.read<String?>('product_name') ?? '',
                variantName: row.read<String?>('variant_name'),
                sku: row.read<String?>('sku') ?? '',
                systemQtySnapshot: row.read<int>('system_qty_snapshot'),
                countedQty: row.read<int?>('counted_qty'),
                unitCostMinorSnapshot:
                    row.read<int>('unit_cost_minor_snapshot'),
                abcClass: AbcClass.fromCode(row.read<String>('abc_class')),
              ),
            );
          }
          final counted = lines.where((line) => line.isCounted).length;
          final differing = lines.where((line) => line.hasVariance).length;
          final totalVariance = lines.fold<int>(
            0,
            (sum, line) => sum + line.varianceValueMinor,
          );
          final summary = StockCountSheetSummary(
            id: first.read<String>('id'),
            organizationId: first.read<String>('organization_id'),
            branchId: first.read<String>('branch_id'),
            branchName: first.read<String>('branch_name'),
            status: StockCountStatus.fromCode(first.read<String>('status')),
            scopeType:
                StockCountScope.fromCode(first.read<String>('scope_type')),
            scopeValue: first.read<String?>('scope_value'),
            scopeDescription: first.read<String>('scope_description'),
            createdBy: first.read<String>('created_by'),
            createdByName: first.read<String?>('created_by_name'),
            submittedByName: first.read<String?>('submitted_by_name'),
            approvedByName: first.read<String?>('approved_by_name'),
            rejectReason: first.read<String?>('reject_reason'),
            createdAt: first.read<DateTime>('created_at'),
            submittedAt: first.read<DateTime?>('submitted_at'),
            approvedAt: first.read<DateTime?>('approved_at'),
            rejectedAt: first.read<DateTime?>('rejected_at'),
            lineCount: lines.length,
            countedLineCount: counted,
            differingLineCount: differing,
            totalVarianceValueMinor: totalVariance,
          );
          return StockCountSheetDetail(summary: summary, lines: lines);
        });
  }

  StockCountSheetSummary _mapSummaryRow(QueryRow row) => StockCountSheetSummary(
        id: row.read<String>('id'),
        organizationId: row.read<String>('organization_id'),
        branchId: row.read<String>('branch_id'),
        branchName: row.read<String>('branch_name'),
        status: StockCountStatus.fromCode(row.read<String>('status')),
        scopeType: StockCountScope.fromCode(row.read<String>('scope_type')),
        scopeValue: row.read<String?>('scope_value'),
        scopeDescription: row.read<String>('scope_description'),
        createdBy: row.read<String>('created_by'),
        createdByName: row.read<String?>('created_by_name'),
        submittedByName: row.read<String?>('submitted_by_name'),
        approvedByName: row.read<String?>('approved_by_name'),
        rejectReason: row.read<String?>('reject_reason'),
        createdAt: row.read<DateTime>('created_at'),
        submittedAt: row.read<DateTime?>('submitted_at'),
        approvedAt: row.read<DateTime?>('approved_at'),
        rejectedAt: row.read<DateTime?>('rejected_at'),
        lineCount: (row.read<num?>('line_count') ?? 0).toInt(),
        countedLineCount: (row.read<num?>('counted_line_count') ?? 0).toInt(),
        differingLineCount:
            (row.read<num?>('differing_line_count') ?? 0).toInt(),
        totalVarianceValueMinor:
            (row.read<num?>('total_variance_value_minor') ?? 0).toInt(),
      );

  @override
  Future<Result<String>> createSheet({
    required String organizationId,
    required String userId,
    required String deviceId,
    required StockCountDraft draft,
  }) async {
    try {
      if (!await _requireManage(organizationId, userId)) {
        return const FailureResult(
          PermissionFailure('You are not allowed to manage stock counts.'),
        );
      }
      final targetIds =
          draft.variantIds.where((id) => id.trim().isNotEmpty).toSet();
      if (draft.scopeType == StockCountScope.manual && targetIds.isEmpty) {
        return const FailureResult(
          ValidationFailure('Select at least one product for a manual count.'),
        );
      }
      if ((draft.scopeType == StockCountScope.category ||
              draft.scopeType == StockCountScope.abcClass) &&
          (draft.scopeValue == null || draft.scopeValue!.trim().isEmpty)) {
        return const FailureResult(
          ValidationFailure('Choose the scope for this stock count.'),
        );
      }
      String? categoryId;
      AbcClass? abcFilter;
      if (draft.scopeType == StockCountScope.category) {
        categoryId = draft.scopeValue;
      } else if (draft.scopeType == StockCountScope.abcClass) {
        final code = draft.scopeValue!.trim().toUpperCase();
        if (!const {'A', 'B', 'C'}.contains(code)) {
          return const FailureResult(
            ValidationFailure('Choose ABC class A, B or C.'),
          );
        }
        abcFilter = AbcClass.fromCode(code);
      }

      final sheetId = await _database.transaction<String>(() async {
        await _branchAccess.require(
          userId: userId,
          organizationId: organizationId,
          branchId: draft.branchId,
          action: 'count stock in this branch',
        );
        final now = DateTime.now();
        final classes = await _abcClasses(organizationId, now);
        final all = await _activeVariants(
          organizationId,
          draft.branchId,
        );
        final filtered = all.where((variant) {
          if (draft.scopeType == StockCountScope.category) {
            return variant.categoryId == categoryId;
          }
          if (draft.scopeType == StockCountScope.abcClass) {
            return (classes[variant.variantId] ?? AbcClass.c) == abcFilter;
          }
          if (draft.scopeType == StockCountScope.manual) {
            return targetIds.contains(variant.variantId);
          }
          return true;
        }).toList();
        if (filtered.isEmpty) {
          throw const _StockCountRuleException(
            'No active products match this count scope.',
          );
        }
        var description = draft.scopeDescription.trim();
        if (description.isEmpty) {
          description = switch (draft.scopeType) {
            StockCountScope.all => 'All products',
            StockCountScope.category =>
              await _categoryName(organizationId, draft.scopeValue!) ??
                  'Category ${draft.scopeValue}',
            StockCountScope.abcClass =>
              'ABC class ${draft.scopeValue!.trim().toUpperCase()}',
            StockCountScope.manual =>
              'Manual selection (${filtered.length} items)',
          };
        }
        return _insertSheet(
          organizationId: organizationId,
          userId: userId,
          deviceId: deviceId,
          branchId: draft.branchId,
          scope: draft.scopeType,
          scopeValue: draft.scopeType == StockCountScope.all
              ? null
              : draft.scopeValue?.trim(),
          description: description,
          targets: filtered,
          classes: classes,
          now: now,
        );
      });
      return Success(sheetId);
    } on BranchAccessException catch (error) {
      return FailureResult(error.toFailure());
    } on _StockCountRuleException catch (error) {
      return FailureResult(ValidationFailure(error.message));
    } catch (error, stack) {
      AppLogger.error(
        'Stock count creation failed',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(
        DatabaseFailure('Could not create the stock count.'),
      );
    }
  }

  @override
  Future<Result<void>> saveCounts({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String sheetId,
    required List<StockCountCountInput> counts,
  }) async {
    if (counts.isEmpty) {
      return const FailureResult(
        ValidationFailure('Enter at least one counted quantity.'),
      );
    }
    for (final count in counts) {
      if (count.countedQty != null && count.countedQty! < 0) {
        return const FailureResult(
          ValidationFailure('Counted quantities cannot be negative.'),
        );
      }
    }
    try {
      if (!await _requireManage(organizationId, userId)) {
        return const FailureResult(
          PermissionFailure('You are not allowed to manage stock counts.'),
        );
      }
      await _database.transaction(() async {
        final sheet = await _loadSheet(organizationId, sheetId);
        await _branchAccess.require(
          userId: userId,
          organizationId: organizationId,
          branchId: sheet.branchId,
          action: 'count stock in this branch',
        );
        final status = StockCountStatus.fromCode(sheet.status);
        if (!status.isEditable) {
          throw const _StockCountRuleException(
            'Only draft or counting sheets can be edited.',
          );
        }
        final lines = await (_database.select(_database.stockCountLines)
              ..where((line) => line.sheetId.equals(sheetId)))
            .get();
        final byVariant = {
          for (final line in lines) line.variantId: line,
        };
        final now = DateTime.now();
        for (final input in counts) {
          final line = byVariant[input.variantId];
          if (line == null) {
            throw const _StockCountRuleException(
              'A counted product is not part of this sheet.',
            );
          }
          await (_database.update(_database.stockCountLines)
                ..where((row) => row.id.equals(line.id)))
              .write(
            StockCountLinesCompanion(
              countedQty: Value(input.countedQty),
              updatedAt: Value(now),
            ),
          );
        }
        final refreshed = await (_database.select(_database.stockCountLines)
              ..where((line) => line.sheetId.equals(sheetId)))
            .get();
        final anyCounted = refreshed.any((line) => line.countedQty != null);
        final nextStatus = status == StockCountStatus.draft && anyCounted
            ? StockCountStatus.counting
            : status;
        final nextVersion = sheet.version + 1;
        await (_database.update(_database.stockCountSheets)
              ..where((row) => row.id.equals(sheetId)))
            .write(
          StockCountSheetsCompanion(
            status: Value(nextStatus.code),
            updatedAt: Value(now),
            version: Value(nextVersion),
          ),
        );
        final updated = await _loadSheet(organizationId, sheetId);
        await AuditEventWriter(_database).record(
          organizationId: organizationId,
          branchId: sheet.branchId,
          actorUserId: userId,
          action: 'STOCK_COUNT_COUNTS_SAVED',
          entityType: 'stock_count',
          entityId: sheetId,
          occurredAt: now,
          details: {
            'counted_lines':
                refreshed.where((line) => line.countedQty != null).length,
            'line_count': refreshed.length,
          },
        );
        await _syncOutbox.enqueue(
          organizationId: organizationId,
          entityType: 'stock_count',
          entityId: sheetId,
          operation: SyncOperation.upsert,
          payload: await _sheetPayload(updated),
          baseVersion: sheet.version,
          localVersion: nextVersion,
          deviceId: deviceId,
          userId: userId,
        );
      });
      return const Success(null);
    } on BranchAccessException catch (error) {
      return FailureResult(error.toFailure());
    } on _StockCountRuleException catch (error) {
      return FailureResult(ValidationFailure(error.message));
    } catch (error, stack) {
      AppLogger.error(
        'Saving stock count failed',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(
        DatabaseFailure('Could not save the counted quantities.'),
      );
    }
  }

  @override
  Future<Result<StockCountApprovalResult?>> submitSheet({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String sheetId,
  }) async {
    try {
      if (!await _requireManage(organizationId, userId)) {
        return const FailureResult(
          PermissionFailure('You are not allowed to manage stock counts.'),
        );
      }
      final result = await _database.transaction<StockCountApprovalResult?>(
        () async {
          final sheet = await _loadSheet(organizationId, sheetId);
          await _branchAccess.require(
            userId: userId,
            organizationId: organizationId,
            branchId: sheet.branchId,
            action: 'submit a stock count in this branch',
          );
          final status = StockCountStatus.fromCode(sheet.status);
          if (!status.isEditable) {
            throw const _StockCountRuleException(
              'Only draft or counting sheets can be submitted.',
            );
          }
          final lines = await (_database.select(_database.stockCountLines)
                ..where((line) => line.sheetId.equals(sheetId)))
              .get();
          if (lines.isEmpty) {
            throw const _StockCountRuleException(
              'This stock count has no lines.',
            );
          }
          if (lines.any((line) => line.countedQty == null)) {
            throw const _StockCountRuleException(
              'Enter a counted quantity for every line before submitting.',
            );
          }
          final now = DateTime.now();
          final nextVersion = sheet.version + 1;
          await (_database.update(_database.stockCountSheets)
                ..where((row) => row.id.equals(sheetId)))
              .write(
            StockCountSheetsCompanion(
              status: Value(StockCountStatus.submitted.code),
              submittedBy: Value(userId),
              submittedAt: Value(now),
              updatedAt: Value(now),
              version: Value(nextVersion),
            ),
          );
          final submitted = await _loadSheet(organizationId, sheetId);
          await AuditEventWriter(_database).record(
            organizationId: organizationId,
            branchId: sheet.branchId,
            actorUserId: userId,
            action: 'STOCK_COUNT_SUBMITTED',
            entityType: 'stock_count',
            entityId: sheetId,
            occurredAt: now,
            details: {
              'line_count': lines.length,
              'counted_lines': lines.length,
            },
          );
          await _syncOutbox.enqueue(
            organizationId: organizationId,
            entityType: 'stock_count',
            entityId: sheetId,
            operation: SyncOperation.upsert,
            payload: await _sheetPayload(submitted),
            baseVersion: sheet.version,
            localVersion: nextVersion,
            deviceId: deviceId,
            userId: userId,
          );

          final settings = await OrganizationSettingsRepositoryImpl(_database)
              .read(organizationId);
          if (_shouldAutoApprove(
            settings: settings,
            lines: lines,
          )) {
            return _approveInternal(
              organizationId: organizationId,
              userId: userId,
              deviceId: deviceId,
              sheet: submitted,
              now: now,
              autoApproved: true,
            );
          }
          return null;
        },
      );
      return Success(result);
    } on BranchAccessException catch (error) {
      return FailureResult(error.toFailure());
    } on _StockCountRuleException catch (error) {
      return FailureResult(ValidationFailure(error.message));
    } catch (error, stack) {
      AppLogger.error(
        'Submitting stock count failed',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(
        DatabaseFailure('Could not submit the stock count.'),
      );
    }
  }

  @override
  Future<Result<StockCountApprovalResult>> approveSheet({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String sheetId,
  }) async {
    try {
      if (!await _requireManage(organizationId, userId)) {
        return const FailureResult(
          PermissionFailure('You are not allowed to manage stock counts.'),
        );
      }
      final result = await _database.transaction<StockCountApprovalResult>(
        () async {
          final sheet = await _loadSheet(organizationId, sheetId);
          await _branchAccess.require(
            userId: userId,
            organizationId: organizationId,
            branchId: sheet.branchId,
            action: 'approve a stock count in this branch',
          );
          if (StockCountStatus.fromCode(sheet.status) !=
              StockCountStatus.submitted) {
            throw const _StockCountRuleException(
              'Only submitted sheets can be approved.',
            );
          }
          return _approveInternal(
            organizationId: organizationId,
            userId: userId,
            deviceId: deviceId,
            sheet: sheet,
            now: DateTime.now(),
            autoApproved: false,
          );
        },
      );
      return Success(result);
    } on BranchAccessException catch (error) {
      return FailureResult(error.toFailure());
    } on _StockCountRuleException catch (error) {
      return FailureResult(ValidationFailure(error.message));
    } catch (error, stack) {
      AppLogger.error(
        'Approving stock count failed',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(
        DatabaseFailure('Could not approve the stock count.'),
      );
    }
  }

  @override
  Future<Result<void>> rejectSheet({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String sheetId,
    required String reason,
  }) async {
    final trimmed = reason.trim();
    if (trimmed.isEmpty) {
      return const FailureResult(
        ValidationFailure('A rejection reason is required.'),
      );
    }
    try {
      if (!await _requireManage(organizationId, userId)) {
        return const FailureResult(
          PermissionFailure('You are not allowed to manage stock counts.'),
        );
      }
      await _database.transaction(() async {
        final sheet = await _loadSheet(organizationId, sheetId);
        await _branchAccess.require(
          userId: userId,
          organizationId: organizationId,
          branchId: sheet.branchId,
          action: 'reject a stock count in this branch',
        );
        if (StockCountStatus.fromCode(sheet.status) !=
            StockCountStatus.submitted) {
          throw const _StockCountRuleException(
            'Only submitted sheets can be rejected.',
          );
        }
        final now = DateTime.now();
        final nextVersion = sheet.version + 1;
        await (_database.update(_database.stockCountSheets)
              ..where((row) => row.id.equals(sheetId)))
            .write(
          StockCountSheetsCompanion(
            status: Value(StockCountStatus.rejected.code),
            rejectReason: Value(trimmed),
            rejectedAt: Value(now),
            updatedAt: Value(now),
            version: Value(nextVersion),
          ),
        );
        final updated = await _loadSheet(organizationId, sheetId);
        await AuditEventWriter(_database).record(
          organizationId: organizationId,
          branchId: sheet.branchId,
          actorUserId: userId,
          action: 'STOCK_COUNT_REJECTED',
          entityType: 'stock_count',
          entityId: sheetId,
          occurredAt: now,
          details: {
            'reason_length': trimmed.length,
            'line_count': (await (_database.select(_database.stockCountLines)
                      ..where((line) => line.sheetId.equals(sheetId)))
                    .get())
                .length,
          },
        );
        await _syncOutbox.enqueue(
          organizationId: organizationId,
          entityType: 'stock_count',
          entityId: sheetId,
          operation: SyncOperation.upsert,
          payload: await _sheetPayload(updated),
          baseVersion: sheet.version,
          localVersion: nextVersion,
          deviceId: deviceId,
          userId: userId,
        );
      });
      return const Success(null);
    } on BranchAccessException catch (error) {
      return FailureResult(error.toFailure());
    } on _StockCountRuleException catch (error) {
      return FailureResult(ValidationFailure(error.message));
    } catch (error, stack) {
      AppLogger.error(
        'Rejecting stock count failed',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(
        DatabaseFailure('Could not reject the stock count.'),
      );
    }
  }

  @override
  Future<Result<void>> refreshAbc({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String sheetId,
  }) async {
    try {
      if (!await _requireManage(organizationId, userId)) {
        return const FailureResult(
          PermissionFailure('You are not allowed to manage stock counts.'),
        );
      }
      await _database.transaction(() async {
        final sheet = await _loadSheet(organizationId, sheetId);
        await _branchAccess.require(
          userId: userId,
          organizationId: organizationId,
          branchId: sheet.branchId,
          action: 'refresh ABC classes in this branch',
        );
        final status = StockCountStatus.fromCode(sheet.status);
        if (!status.isEditable) {
          throw const _StockCountRuleException(
            'ABC classes can only be refreshed on draft or counting sheets.',
          );
        }
        final now = DateTime.now();
        final classes = await _abcClasses(organizationId, now);
        final lines = await (_database.select(_database.stockCountLines)
              ..where((line) => line.sheetId.equals(sheetId)))
            .get();
        var changed = 0;
        for (final line in lines) {
          final nextClass = (classes[line.variantId] ?? AbcClass.c).code;
          if (nextClass == line.abcClass) continue;
          changed++;
          await (_database.update(_database.stockCountLines)
                ..where((row) => row.id.equals(line.id)))
              .write(
            StockCountLinesCompanion(
              abcClass: Value(nextClass),
              updatedAt: Value(now),
            ),
          );
        }
        final nextVersion = sheet.version + 1;
        await (_database.update(_database.stockCountSheets)
              ..where((row) => row.id.equals(sheetId)))
            .write(
          StockCountSheetsCompanion(
            updatedAt: Value(now),
            version: Value(nextVersion),
          ),
        );
        final updated = await _loadSheet(organizationId, sheetId);
        await AuditEventWriter(_database).record(
          organizationId: organizationId,
          branchId: sheet.branchId,
          actorUserId: userId,
          action: 'STOCK_COUNT_ABC_REFRESHED',
          entityType: 'stock_count',
          entityId: sheetId,
          occurredAt: now,
          details: {
            'changed_lines': changed,
            'line_count': lines.length,
          },
        );
        await _syncOutbox.enqueue(
          organizationId: organizationId,
          entityType: 'stock_count',
          entityId: sheetId,
          operation: SyncOperation.upsert,
          payload: await _sheetPayload(updated),
          baseVersion: sheet.version,
          localVersion: nextVersion,
          deviceId: deviceId,
          userId: userId,
        );
      });
      return const Success(null);
    } on BranchAccessException catch (error) {
      return FailureResult(error.toFailure());
    } on _StockCountRuleException catch (error) {
      return FailureResult(ValidationFailure(error.message));
    } catch (error, stack) {
      AppLogger.error(
        'Refreshing ABC classes failed',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(
        DatabaseFailure('Could not refresh ABC classes.'),
      );
    }
  }

  @override
  Future<Result<List<String>>> generateDueCounts({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String branchId,
  }) async {
    try {
      if (!await _requireManage(organizationId, userId)) {
        return const FailureResult(
          PermissionFailure('You are not allowed to manage stock counts.'),
        );
      }
      final created = await _database.transaction<List<String>>(() async {
        await _branchAccess.require(
          userId: userId,
          organizationId: organizationId,
          branchId: branchId,
          action: 'generate stock counts in this branch',
        );
        final now = DateTime.now();
        final classes = await _abcClasses(organizationId, now);
        final variants = await _activeVariants(organizationId, branchId);
        final lastRows = await _database.customSelect(
          '''
SELECT l.variant_id AS variant_id, MAX(s.approved_at) AS last_approved_at
FROM stock_count_lines l
INNER JOIN stock_count_sheets s ON s.id = l.sheet_id
WHERE s.organization_id = ? AND s.branch_id = ? AND s.status = 'approved'
  AND s.deleted_at IS NULL
GROUP BY l.variant_id''',
          variables: [
            Variable.withString(organizationId),
            Variable.withString(branchId),
          ],
          readsFrom: {
            _database.stockCountSheets,
            _database.stockCountLines,
          },
        ).get();
        final lastApproved = <String, DateTime?>{
          for (final row in lastRows)
            row.read<String>('variant_id'):
                row.read<DateTime?>('last_approved_at'),
        };
        final dueByClass = <AbcClass, List<_TargetVariant>>{
          for (final value in AbcClass.values) value: [],
        };
        for (final variant in variants) {
          final abcClass = classes[variant.variantId] ?? AbcClass.c;
          if (AbcRules.isDue(
            abcClass: abcClass,
            lastApprovedAt: lastApproved[variant.variantId],
            now: now,
          )) {
            dueByClass[abcClass]!.add(variant);
          }
        }
        final ids = <String>[];
        for (final entry in dueByClass.entries) {
          if (entry.value.isEmpty) continue;
          final id = await _insertSheet(
            organizationId: organizationId,
            userId: userId,
            deviceId: deviceId,
            branchId: branchId,
            scope: StockCountScope.abcClass,
            scopeValue: entry.key.code,
            description: 'Due ${entry.key.code} count',
            targets: entry.value,
            classes: classes,
            now: now,
          );
          ids.add(id);
        }
        return ids;
      });
      return Success(created);
    } on BranchAccessException catch (error) {
      return FailureResult(error.toFailure());
    } on _StockCountRuleException catch (error) {
      return FailureResult(ValidationFailure(error.message));
    } catch (error, stack) {
      AppLogger.error(
        'Generating due stock counts failed',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(
        DatabaseFailure('Could not generate due stock counts.'),
      );
    }
  }

  Future<StockCountApprovalResult> _approveInternal({
    required String organizationId,
    required String userId,
    required String deviceId,
    required StockCountSheetRow sheet,
    required DateTime now,
    required bool autoApproved,
  }) async {
    final lines = await (_database.select(_database.stockCountLines)
          ..where((line) => line.sheetId.equals(sheet.id)))
        .get();
    final labels = await _variantLabels(lines.map((line) => line.variantId));
    final pending = <_PendingCountLine>[];
    final driftedLabels = <String>[];
    var totalVarianceValueMinor = 0;
    for (final line in lines) {
      final counted = line.countedQty;
      if (counted == null) {
        throw const _StockCountRuleException(
          'Every line must be counted before approval.',
        );
      }
      totalVarianceValueMinor +=
          (counted - line.systemQtySnapshot).abs() * line.unitCostMinorSnapshot;
      final level = await (_database.select(_database.inventoryLevels)
            ..where(
              (row) =>
                  row.branchId.equals(sheet.branchId) &
                  row.productVariantId.equals(line.variantId),
            ))
          .getSingleOrNull();
      final current = level?.quantityOnHand ?? 0;
      if (current != line.systemQtySnapshot) {
        driftedLabels.add(labels[line.variantId] ?? line.variantId);
      }
      final delta = counted - current;
      if (delta != 0) {
        pending.add(
          _PendingCountLine(
            line: line,
            level: level,
            currentQuantity: current,
            countedQuantity: counted,
            delta: delta,
          ),
        );
      }
    }

    if (pending.isNotEmpty) {
      final adjustmentId = _uuid.v4();
      final note = 'Stock count: ${sheet.scopeDescription}';
      await _database.into(_database.stockAdjustments).insert(
            StockAdjustmentsCompanion.insert(
              id: adjustmentId,
              organizationId: organizationId,
              branchId: sheet.branchId,
              reason: 'Count correction',
              reasonCode: const Value('count_correction'),
              note: Value(note),
              createdBy: Value(userId),
              createdAt: Value(now),
            ),
          );
      for (final item in pending) {
        final line = item.line;
        await _database.into(_database.stockAdjustmentItems).insert(
              StockAdjustmentItemsCompanion.insert(
                id: _uuid.v4(),
                adjustmentId: adjustmentId,
                productVariantId: line.variantId,
                previousQuantity: item.currentQuantity,
                countedQuantity: item.countedQuantity,
                quantityDelta: item.delta,
              ),
            );
        final next = item.currentQuantity + item.delta;
        final level = item.level;
        if (level == null) {
          await _database.into(_database.inventoryLevels).insert(
                InventoryLevelsCompanion.insert(
                  id: _uuid.v4(),
                  organizationId: organizationId,
                  branchId: sheet.branchId,
                  productVariantId: line.variantId,
                  quantityOnHand: Value(next),
                  updatedAt: Value(now),
                ),
              );
        } else {
          await (_database.update(_database.inventoryLevels)
                ..where((row) => row.id.equals(level.id)))
              .write(
            InventoryLevelsCompanion(
              quantityOnHand: Value(next),
              updatedAt: Value(now),
              version: Value(level.version + 1),
            ),
          );
        }
        await _database.into(_database.stockMovements).insert(
              StockMovementsCompanion.insert(
                id: _uuid.v4(),
                organizationId: organizationId,
                branchId: sheet.branchId,
                productVariantId: line.variantId,
                movementType: item.delta > 0
                    ? 'adjustment_increase'
                    : 'adjustment_decrease',
                quantityDelta: item.delta,
                quantityAfter: next,
                unitCostMinor: Value(line.unitCostMinorSnapshot),
                referenceType: const Value('stock_adjustment'),
                referenceId: Value(adjustmentId),
                reason: const Value('Count correction'),
                reasonCode: const Value('count_correction'),
                note: Value('$note (${sheet.id})'),
                createdBy: Value(userId),
                deviceId: Value(deviceId),
                idempotencyKey:
                    Value('stock_count:${sheet.id}:${line.variantId}'),
                createdAt: Value(now),
              ),
            );
      }
      await AuditEventWriter(_database).record(
        organizationId: organizationId,
        branchId: sheet.branchId,
        actorUserId: userId,
        action: 'STOCK_ADJUSTMENT_CREATED',
        entityType: 'stock_adjustment',
        entityId: adjustmentId,
        referenceType: 'stock_count',
        referenceId: sheet.id,
        occurredAt: now,
        details: {
          'reason_code': 'count_correction',
          'line_count': pending.length,
        },
      );
      await _syncOutbox.enqueue(
        organizationId: organizationId,
        entityType: 'stock_adjustment',
        entityId: adjustmentId,
        operation: SyncOperation.upsert,
        payload: {
          'id': adjustmentId,
          'branch_id': sheet.branchId,
          'sheet_id': sheet.id,
          'reason_code': 'count_correction',
          'updated_at': now.toIso8601String(),
          'lines': [
            for (final item in pending)
              {
                'variant_id': item.line.variantId,
                'previous_quantity': item.currentQuantity,
                'counted_quantity': item.countedQuantity,
                'quantity_delta': item.delta,
              },
          ],
        },
        baseVersion: 0,
        localVersion: 1,
        deviceId: deviceId,
        userId: userId,
      );
    }

    final nextVersion = sheet.version + 1;
    await (_database.update(_database.stockCountSheets)
          ..where((row) => row.id.equals(sheet.id)))
        .write(
      StockCountSheetsCompanion(
        status: Value(StockCountStatus.approved.code),
        approvedBy: Value(userId),
        approvedAt: Value(now),
        updatedAt: Value(now),
        version: Value(nextVersion),
      ),
    );
    final updated = await _loadSheet(organizationId, sheet.id);
    await AuditEventWriter(_database).record(
      organizationId: organizationId,
      branchId: sheet.branchId,
      actorUserId: userId,
      action:
          autoApproved ? 'STOCK_COUNT_AUTO_APPROVED' : 'STOCK_COUNT_APPROVED',
      entityType: 'stock_count',
      entityId: sheet.id,
      occurredAt: now,
      details: {
        'adjusted_line_count': pending.length,
        'total_variance_value_minor': totalVarianceValueMinor,
        'drifted_line_count': driftedLabels.length,
        'auto_approved': autoApproved,
      },
    );
    await _syncOutbox.enqueue(
      organizationId: organizationId,
      entityType: 'stock_count',
      entityId: sheet.id,
      operation: SyncOperation.upsert,
      payload: await _sheetPayload(updated),
      baseVersion: sheet.version,
      localVersion: nextVersion,
      deviceId: deviceId,
      userId: userId,
    );
    return StockCountApprovalResult(
      adjustedLineCount: pending.length,
      totalVarianceValueMinor: totalVarianceValueMinor,
      driftedVariantLabels: driftedLabels,
      autoApproved: autoApproved,
    );
  }

  bool _shouldAutoApprove({
    required OrganizationSettings settings,
    required List<StockCountLineRow> lines,
  }) {
    if (settings.stockCountAutoApproveLineValueMinor <= 0 ||
        settings.stockCountAutoApproveSheetValueMinor <= 0 ||
        settings.stockCountAutoApproveMaxLines <= 0) {
      return false;
    }
    var total = 0;
    var differing = 0;
    for (final line in lines) {
      final counted = line.countedQty;
      if (counted == null) return false;
      final variance = (counted - line.systemQtySnapshot).abs();
      if (variance == 0) continue;
      final value = variance * line.unitCostMinorSnapshot;
      if (value > settings.stockCountAutoApproveLineValueMinor) return false;
      total += value;
      differing++;
    }
    if (differing > settings.stockCountAutoApproveMaxLines) return false;
    return total <= settings.stockCountAutoApproveSheetValueMinor;
  }

  Future<String> _insertSheet({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String branchId,
    required StockCountScope scope,
    required String? scopeValue,
    required String description,
    required List<_TargetVariant> targets,
    required Map<String, AbcClass> classes,
    required DateTime now,
  }) async {
    final sheetId = _uuid.v4();
    await _database.into(_database.stockCountSheets).insert(
          StockCountSheetsCompanion.insert(
            id: sheetId,
            organizationId: organizationId,
            branchId: branchId,
            status: Value(StockCountStatus.draft.code),
            scopeType: Value(scope.code),
            scopeValue: Value(scopeValue),
            scopeDescription: description,
            createdBy: userId,
            createdAt: Value(now),
            updatedAt: Value(now),
            version: const Value(1),
          ),
        );
    for (final target in targets) {
      await _database.into(_database.stockCountLines).insert(
            StockCountLinesCompanion.insert(
              id: _uuid.v4(),
              sheetId: sheetId,
              variantId: target.variantId,
              systemQtySnapshot: target.quantityOnHand,
              unitCostMinorSnapshot: target.costPriceMinor,
              abcClass: Value((classes[target.variantId] ?? AbcClass.c).code),
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
          );
    }
    final row = await _loadSheet(organizationId, sheetId);
    await AuditEventWriter(_database).record(
      organizationId: organizationId,
      branchId: branchId,
      actorUserId: userId,
      action: 'STOCK_COUNT_CREATED',
      entityType: 'stock_count',
      entityId: sheetId,
      occurredAt: now,
      details: {
        'scope': scope.code,
        'line_count': targets.length,
      },
    );
    await _syncOutbox.enqueue(
      organizationId: organizationId,
      entityType: 'stock_count',
      entityId: sheetId,
      operation: SyncOperation.upsert,
      payload: await _sheetPayload(row),
      baseVersion: 0,
      localVersion: 1,
      deviceId: deviceId,
      userId: userId,
    );
    return sheetId;
  }

  Future<Map<String, Object?>> _sheetPayload(StockCountSheetRow row) async {
    final lines = await (_database.select(_database.stockCountLines)
          ..where((line) => line.sheetId.equals(row.id)))
        .get();
    return {
      'id': row.id,
      'branch_id': row.branchId,
      'status': row.status,
      'scope_type': row.scopeType,
      'scope_value': row.scopeValue,
      'scope_description': row.scopeDescription,
      'created_by': row.createdBy,
      'submitted_by': row.submittedBy,
      'approved_by': row.approvedBy,
      'reject_reason': row.rejectReason,
      'submitted_at': row.submittedAt?.toIso8601String(),
      'approved_at': row.approvedAt?.toIso8601String(),
      'rejected_at': row.rejectedAt?.toIso8601String(),
      'updated_at': row.updatedAt.toIso8601String(),
      'version': row.version,
      'lines': [
        for (final line in lines)
          {
            'id': line.id,
            'variant_id': line.variantId,
            'system_qty_snapshot': line.systemQtySnapshot,
            'counted_qty': line.countedQty,
            'unit_cost_minor_snapshot': line.unitCostMinorSnapshot,
            'abc_class': line.abcClass,
          },
      ],
    };
  }

  Future<StockCountSheetRow> _loadSheet(
    String organizationId,
    String sheetId,
  ) async {
    final row = await (_database.select(_database.stockCountSheets)
          ..where(
            (sheet) =>
                sheet.id.equals(sheetId) &
                sheet.organizationId.equals(organizationId) &
                sheet.deletedAt.isNull(),
          ))
        .getSingleOrNull();
    if (row == null) {
      throw const _StockCountRuleException('Stock count sheet not found.');
    }
    return row;
  }

  Future<List<_TargetVariant>> _activeVariants(
    String organizationId,
    String branchId,
  ) async {
    final rows = await _database.customSelect(
      '''
SELECT v.id AS variant_id, p.name AS product_name, v.name AS variant_name,
       v.sku AS sku, COALESCE(l.quantity_on_hand, 0) AS quantity_on_hand,
       v.cost_price_minor AS cost_price_minor, p.category_id AS category_id
FROM product_variants v
INNER JOIN products p ON p.id = v.product_id
LEFT JOIN inventory_levels l ON l.product_variant_id = v.id
  AND l.branch_id = ?
WHERE v.organization_id = ? AND v.is_active = 1
  AND v.deleted_at IS NULL AND p.is_active = 1 AND p.deleted_at IS NULL
ORDER BY p.name COLLATE NOCASE, v.sku COLLATE NOCASE''',
      variables: [
        Variable.withString(branchId),
        Variable.withString(organizationId),
      ],
      readsFrom: {
        _database.productVariants,
        _database.products,
        _database.inventoryLevels,
      },
    ).get();
    return [
      for (final row in rows)
        _TargetVariant(
          variantId: row.read<String>('variant_id'),
          productName: row.read<String>('product_name'),
          variantName: row.read<String?>('variant_name'),
          sku: row.read<String>('sku'),
          quantityOnHand: row.read<int>('quantity_on_hand'),
          costPriceMinor: row.read<int>('cost_price_minor'),
          categoryId: row.read<String?>('category_id'),
        ),
    ];
  }

  Future<Map<String, AbcClass>> _abcClasses(
    String organizationId,
    DateTime now,
  ) async {
    final variants = await (_database.select(_database.productVariants)
          ..where(
            (row) =>
                row.organizationId.equals(organizationId) &
                row.isActive.equals(true) &
                row.deletedAt.isNull(),
          ))
        .get();
    final cutoff = now.subtract(const Duration(days: 90));
    final revenueRows = await _database.customSelect(
      '''
SELECT si.product_variant_id AS variant_id,
       COALESCE(SUM(
         CASE
           WHEN (si.line_total_minor - si.line_discount_minor -
                 si.promotion_saving_minor) > 0
           THEN (si.line_total_minor - si.line_discount_minor -
                 si.promotion_saving_minor)
           ELSE 0
         END), 0) AS revenue
FROM sale_items si
INNER JOIN sales s ON s.id = si.sale_id
WHERE s.organization_id = ? AND s.status != 'voided'
  AND s.completed_at >= ?
GROUP BY si.product_variant_id''',
      variables: [
        Variable.withString(organizationId),
        Variable<DateTime>(cutoff),
      ],
      readsFrom: {_database.saleItems, _database.sales},
    ).get();
    final revenue = <String, int>{
      for (final row in revenueRows)
        row.read<String>('variant_id'): row.read<int>('revenue'),
    };
    final revenueByVariant = <String, int>{
      for (final variant in variants) variant.id: revenue[variant.id] ?? 0,
    };
    return AbcRules.classify(revenueByVariant);
  }

  Future<Map<String, String>> _variantLabels(
    Iterable<String> variantIds,
  ) async {
    final ids = variantIds.toSet();
    if (ids.isEmpty) return const {};
    final rows = await _database.customSelect(
      '''
SELECT v.id AS variant_id, p.name AS product_name, v.name AS variant_name
FROM product_variants v
INNER JOIN products p ON p.id = v.product_id
WHERE v.id IN (${List.filled(ids.length, '?').join(', ')})''',
      variables: [for (final id in ids) Variable.withString(id)],
      readsFrom: {_database.productVariants, _database.products},
    ).get();
    return {
      for (final row in rows)
        row.read<String>('variant_id'): _displayName(
          row.read<String>('product_name'),
          row.read<String?>('variant_name'),
        ),
    };
  }

  Future<String?> _categoryName(
    String organizationId,
    String categoryId,
  ) async {
    final row = await (_database.select(_database.categories)
          ..where(
            (category) =>
                category.id.equals(categoryId) &
                category.organizationId.equals(organizationId),
          ))
        .getSingleOrNull();
    return row?.name;
  }

  Future<bool> _requireManage(String organizationId, String userId) =>
      PermissionCheck(_database).has(
        userId: userId,
        organizationId: organizationId,
        permissionCode: ZxPermission.manageStockCounts.code,
      );

  String _displayName(String productName, String? variantName) =>
      variantName == null || variantName.trim().isEmpty
          ? productName
          : '$productName - $variantName';
}

class _TargetVariant {
  const _TargetVariant({
    required this.variantId,
    required this.productName,
    required this.variantName,
    required this.sku,
    required this.quantityOnHand,
    required this.costPriceMinor,
    required this.categoryId,
  });

  final String variantId;
  final String productName;
  final String? variantName;
  final String sku;
  final int quantityOnHand;
  final int costPriceMinor;
  final String? categoryId;
}

class _PendingCountLine {
  const _PendingCountLine({
    required this.line,
    required this.level,
    required this.currentQuantity,
    required this.countedQuantity,
    required this.delta,
  });

  final StockCountLineRow line;
  final InventoryLevelRow? level;
  final int currentQuantity;
  final int countedQuantity;
  final int delta;
}

class _StockCountRuleException implements Exception {
  const _StockCountRuleException(this.message);
  final String message;
}
