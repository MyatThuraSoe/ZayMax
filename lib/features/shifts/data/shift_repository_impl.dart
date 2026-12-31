import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/audit/audit_event_writer.dart';
import '../../../core/database/app_database.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/permissions/branch_access.dart';
import '../../../core/permissions/permission_check.dart';
import '../../../core/permissions/permissions.dart';
import '../../../core/security/password_hasher.dart';
import '../../../core/sync/data/sync_outbox_repository_impl.dart';
import '../../../core/sync/data/sync_outbox_writer.dart';
import '../../../core/sync/domain/sync_entities.dart';
import '../../../core/utils/result.dart';
import '../../settings/data/organization_settings_repository_impl.dart';
import '../domain/entities/shift_entities.dart';
import '../domain/repositories/shift_repository.dart';

class ShiftRepositoryImpl implements ShiftRepository {
  ShiftRepositoryImpl(this._database, this._hasher);

  final AppDatabase _database;
  final PasswordHasher _hasher;
  final Uuid _uuid = const Uuid();

  BranchAccess get _branchAccess => BranchAccess(_database);
  OrganizationSettingsRepositoryImpl get _settings =>
      OrganizationSettingsRepositoryImpl(_database);
  SyncOutboxWriter get _syncOutbox =>
      SyncOutboxWriter(SyncOutboxRepositoryImpl(_database));

  @override
  Stream<CashShiftRow?> watchOpenShift({
    required String organizationId,
    required String branchId,
    required String userId,
    required bool sharedCashDrawer,
  }) {
    final query = _database.select(_database.cashShifts)
      ..where(
        (row) =>
            row.organizationId.equals(organizationId) &
            row.branchId.equals(branchId) &
            row.status.equals('open') &
            row.deletedAt.isNull(),
      )
      ..orderBy([(row) => OrderingTerm.desc(row.openedAt)])
      ..limit(1);
    if (!sharedCashDrawer) {
      query.where((row) => row.cashierId.equals(userId));
    }
    return query.watchSingleOrNull();
  }

  @override
  Stream<int> watchOpenShiftCount({required String organizationId}) {
    final count = _database.cashShifts.id.count();
    return (_database.selectOnly(_database.cashShifts)
          ..addColumns([count])
          ..where(
            _database.cashShifts.organizationId.equals(organizationId) &
                _database.cashShifts.status.equals('open') &
                _database.cashShifts.deletedAt.isNull(),
          ))
        .watchSingle()
        .map((row) => row.read(count) ?? 0);
  }

  @override
  Future<Result<ShiftSummary>> openShift({
    required String organizationId,
    required String branchId,
    required String userId,
    required String deviceId,
    required int openingFloatMinor,
    String? notes,
    String? approverUsername,
    String? approverPassword,
  }) async {
    if (openingFloatMinor < 0) {
      return const FailureResult(
        ValidationFailure('Opening float cannot be negative.'),
      );
    }
    try {
      await _branchAccess.require(
        userId: userId,
        organizationId: organizationId,
        branchId: branchId,
        action: 'open a shift in this branch',
      );
      final permissions = PermissionCheck(_database);
      final canManage = await permissions.has(
        userId: userId,
        organizationId: organizationId,
        permissionCode: ZxPermission.manageShifts.code,
      );
      final canSell = await permissions.has(
        userId: userId,
        organizationId: organizationId,
        permissionCode: ZxPermission.processSales.code,
      );
      if (!canManage && !canSell) {
        return const FailureResult(
          PermissionFailure('You are not allowed to open a cash shift.'),
        );
      }
      final settings = await _settings.read(organizationId);
      String? approvedBy;
      if (settings.sharedCashDrawer &&
          settings.requireManagerApprovalSharedDrawer) {
        final username = approverUsername?.trim().toLowerCase() ?? '';
        final password = approverPassword ?? '';
        if (username.isEmpty || password.isEmpty) {
          return const FailureResult(
            ValidationFailure(
              'Manager approval is required to open the shared drawer.',
            ),
          );
        }
        final approver = await (_database.select(_database.users)
              ..where(
                (row) =>
                    row.username.equals(username) &
                    row.isActive.equals(true) &
                    row.deletedAt.isNull(),
              ))
            .getSingleOrNull();
        if (approver == null ||
            !await _hasher.verify(password, approver.passwordHash)) {
          return const FailureResult(
            AuthenticationFailure(
              'Approver username or password is incorrect.',
            ),
          );
        }
        if (!await permissions.has(
          userId: approver.id,
          organizationId: organizationId,
          permissionCode: ZxPermission.manageShifts.code,
        )) {
          return const FailureResult(
            PermissionFailure('The approver is not allowed to manage shifts.'),
          );
        }
        approvedBy = approver.id;
      }
      final now = DateTime.now();
      final shiftId = _uuid.v4();
      final summary = await _database.transaction<ShiftSummary>(() async {
        await _branchAccess.require(
          userId: userId,
          organizationId: organizationId,
          branchId: branchId,
          action: 'open a shift in this branch',
        );
        final openQuery = _database.select(_database.cashShifts)
          ..where(
            (row) =>
                row.organizationId.equals(organizationId) &
                row.branchId.equals(branchId) &
                row.status.equals('open') &
                row.deletedAt.isNull(),
          );
        if (!settings.sharedCashDrawer) {
          openQuery.where((row) => row.cashierId.equals(userId));
        }
        final alreadyOpen = await openQuery.getSingleOrNull();
        if (alreadyOpen != null) {
          throw const _ShiftRuleException(
            'A shift is already open for this drawer. Close it first.',
          );
        }
        await _database.into(_database.cashShifts).insert(
              CashShiftsCompanion.insert(
                id: shiftId,
                organizationId: organizationId,
                branchId: branchId,
                cashierId: userId,
                openingFloatMinor: Value(openingFloatMinor),
                toleranceMinorSnapshot:
                    Value(settings.cashVarianceToleranceMinor),
                openedAt: now,
                openedBy: userId,
                approvedBy: Value(approvedBy),
                notes: Value(_nullableTrim(notes)),
                createdAt: Value(now),
                updatedAt: Value(now),
              ),
            );
        await AuditEventWriter(_database).record(
          organizationId: organizationId,
          branchId: branchId,
          actorUserId: userId,
          action: 'SHIFT_OPEN',
          entityType: 'cash_shift',
          entityId: shiftId,
          occurredAt: now,
          details: {
            'opening_float_minor': openingFloatMinor,
            'shared_drawer': settings.sharedCashDrawer,
            'approved': approvedBy != null,
          },
        );
        await _syncOutbox.enqueue(
          organizationId: organizationId,
          entityType: 'cash_shift',
          entityId: shiftId,
          operation: SyncOperation.upsert,
          payload: {
            'id': shiftId,
            'branch_id': branchId,
            'cashier_id': userId,
            'status': 'open',
            'opening_float_minor': openingFloatMinor,
            'opened_at': now.toIso8601String(),
          },
          baseVersion: 0,
          localVersion: 1,
          deviceId: deviceId,
          userId: userId,
        );
        final cashier = await (_database.select(_database.users)
              ..where((row) => row.id.equals(userId)))
            .getSingle();
        return _mapSummary(
          await (_database.select(_database.cashShifts)
                ..where((row) => row.id.equals(shiftId)))
              .getSingle(),
          cashierName: cashier.displayName,
        );
      });
      return Success(summary);
    } on BranchAccessException catch (error) {
      return FailureResult(error.toFailure());
    } on _ShiftRuleException catch (error) {
      return FailureResult(ValidationFailure(error.message));
    } catch (error, stack) {
      AppLogger.error('Shift open failed', error: error, stackTrace: stack);
      return const FailureResult(
        DatabaseFailure('Could not open the shift.'),
      );
    }
  }

  @override
  Stream<ShiftBreakdown> watchBreakdown({
    required String organizationId,
    required String shiftId,
  }) {
    final shiftQuery = _database.select(_database.cashShifts)
      ..where(
        (row) =>
            row.id.equals(shiftId) & row.organizationId.equals(organizationId),
      );
    return shiftQuery.watchSingleOrNull().asyncExpand((shift) async* {
      if (shift == null) {
        yield ShiftBreakdown.empty;
        return;
      }
      final settings = await _settings.read(organizationId);
      yield* _breakdownQuery(shift, settings.sharedCashDrawer)
          .watch()
          .map((rows) => _mapBreakdown(shift, rows.first));
    });
  }

  @override
  Future<ShiftBreakdown> breakdown({
    required String organizationId,
    required String shiftId,
  }) async {
    final shift = await (_database.select(_database.cashShifts)
          ..where(
            (row) =>
                row.id.equals(shiftId) &
                row.organizationId.equals(organizationId),
          ))
        .getSingleOrNull();
    if (shift == null) return ShiftBreakdown.empty;
    final settings = await _settings.read(organizationId);
    final rows = await _breakdownQuery(shift, settings.sharedCashDrawer).get();
    return _mapBreakdown(shift, rows.first);
  }

  /// One grouped aggregate over the financial ledger. Rows stamped with the
  /// shift id always count; legacy rows without a stamp fall back to
  /// (branch, time-window, cashier) attribution.
  Selectable<QueryRow> _breakdownQuery(
    CashShiftRow shift,
    bool sharedCashDrawer,
  ) {
    final windowEnd = shift.closedAt ?? DateTime(9999, 12, 31);
    return _database.customSelect(
      'SELECT '
      "COALESCE(SUM(CASE WHEN transaction_type = 'sale_payment' "
      "AND payment_method = 'cash' THEN amount_minor ELSE 0 END), 0) "
      'AS cash_sales_minor, '
      "COALESCE(SUM(CASE WHEN transaction_type IN ('customer_refund', 'sale_void') "
      "AND payment_method = 'cash' THEN -amount_minor ELSE 0 END), 0) "
      'AS cash_refunds_minor, '
      "COALESCE(SUM(CASE WHEN transaction_type = 'customer_payment' "
      "AND payment_method = 'cash' THEN amount_minor ELSE 0 END), 0) "
      'AS account_payments_minor, '
      "COALESCE(SUM(CASE WHEN transaction_type = 'drawer_pay_in' "
      'THEN amount_minor ELSE 0 END), 0) AS pay_ins_minor, '
      "COALESCE(SUM(CASE WHEN transaction_type = 'drawer_pay_out' "
      'THEN -amount_minor ELSE 0 END), 0) AS pay_outs_minor, '
      "COALESCE(SUM(CASE WHEN transaction_type = 'sale_payment' "
      "AND payment_method != 'cash' THEN amount_minor ELSE 0 END), 0) "
      'AS non_cash_sales_minor '
      'FROM financial_transactions '
      'WHERE organization_id = ? '
      'AND (shift_id = ? OR (shift_id IS NULL AND branch_id = ? '
      'AND occurred_at >= ? AND occurred_at < ? AND (? = 1 OR created_by = ?)))',
      variables: [
        Variable.withString(shift.organizationId),
        Variable.withString(shift.id),
        Variable.withString(shift.branchId),
        Variable.withDateTime(shift.openedAt),
        Variable.withDateTime(windowEnd),
        Variable.withBool(sharedCashDrawer),
        Variable.withString(shift.cashierId),
      ],
      readsFrom: {_database.financialTransactions, _database.cashShifts},
    );
  }

  ShiftBreakdown _mapBreakdown(CashShiftRow shift, QueryRow row) =>
      ShiftBreakdown(
        openingFloatMinor: shift.openingFloatMinor,
        cashSalesMinor: row.read<int>('cash_sales_minor'),
        cashRefundsMinor: row.read<int>('cash_refunds_minor'),
        accountPaymentsMinor: row.read<int>('account_payments_minor'),
        payInsMinor: row.read<int>('pay_ins_minor'),
        payOutsMinor: row.read<int>('pay_outs_minor'),
        nonCashSalesMinor: row.read<int>('non_cash_sales_minor'),
      );

  @override
  Stream<List<DrawerOperationEntry>> watchDrawerOperations({
    required String organizationId,
    required String shiftId,
  }) {
    final query = _database.select(_database.drawerOperations).join([
      innerJoin(
        _database.users,
        _database.users.id.equalsExp(_database.drawerOperations.createdBy),
      ),
    ])
      ..where(
        _database.drawerOperations.organizationId.equals(organizationId) &
            _database.drawerOperations.shiftId.equals(shiftId) &
            _database.drawerOperations.deletedAt.isNull(),
      )
      ..orderBy([OrderingTerm.desc(_database.drawerOperations.createdAt)]);
    return query.watch().map(
          (rows) => [
            for (final row in rows)
              DrawerOperationEntry(
                id: row.readTable(_database.drawerOperations).id,
                type: row.readTable(_database.drawerOperations).operationType ==
                        DrawerOperationType.payIn.code
                    ? DrawerOperationType.payIn
                    : DrawerOperationType.payOut,
                amountMinor:
                    row.readTable(_database.drawerOperations).amountMinor,
                createdByName: row.readTable(_database.users).displayName,
                createdAt: row.readTable(_database.drawerOperations).createdAt,
                note: row.readTable(_database.drawerOperations).note,
              ),
          ],
        );
  }

  @override
  Future<Result<void>> recordDrawerOperation({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String shiftId,
    required DrawerOperationType type,
    required int amountMinor,
    String? note,
  }) async {
    if (amountMinor <= 0) {
      return const FailureResult(
        ValidationFailure('Drawer operation amounts must be above zero.'),
      );
    }
    final trimmedNote = _nullableTrim(note);
    if (type == DrawerOperationType.payOut && trimmedNote == null) {
      return const FailureResult(
        ValidationFailure('A note is required for drawer pay-outs.'),
      );
    }
    try {
      final shift = await _loadShift(organizationId, shiftId);
      await _branchAccess.require(
        userId: userId,
        organizationId: organizationId,
        branchId: shift.branchId,
        action: 'operate the drawer in this branch',
      );
      final permissions = PermissionCheck(_database);
      final canManage = await permissions.has(
        userId: userId,
        organizationId: organizationId,
        permissionCode: ZxPermission.manageShifts.code,
      );
      final settings = await _settings.read(organizationId);
      final isOperator = shift.cashierId == userId ||
          (settings.sharedCashDrawer &&
              await permissions.has(
                userId: userId,
                organizationId: organizationId,
                permissionCode: ZxPermission.processSales.code,
              ));
      if (!isOperator && !canManage) {
        return const FailureResult(
          PermissionFailure('You are not allowed to operate this drawer.'),
        );
      }
      final now = DateTime.now();
      final operationId = _uuid.v4();
      await _database.transaction(() async {
        final current = await _loadShift(organizationId, shiftId);
        if (current.status != 'open') {
          throw const _ShiftRuleException('This shift is no longer open.');
        }
        await _database.requireAccountingPeriodOpen(
          organizationId: organizationId,
          occurredAt: now,
        );
        await _database.into(_database.drawerOperations).insert(
              DrawerOperationsCompanion.insert(
                id: operationId,
                organizationId: organizationId,
                branchId: current.branchId,
                shiftId: shiftId,
                operationType: type.code,
                amountMinor: amountMinor,
                note: Value(trimmedNote),
                createdBy: userId,
                createdAt: Value(now),
                updatedAt: Value(now),
              ),
            );
        await _database.into(_database.financialTransactions).insert(
              FinancialTransactionsCompanion.insert(
                id: _uuid.v4(),
                organizationId: organizationId,
                branchId: Value(current.branchId),
                transactionType: type == DrawerOperationType.payIn
                    ? 'drawer_pay_in'
                    : 'drawer_pay_out',
                referenceType: const Value('cash_shift'),
                referenceId: Value(shiftId),
                amountMinor: type == DrawerOperationType.payIn
                    ? amountMinor
                    : -amountMinor,
                paymentMethod: const Value('cash'),
                note: Value(trimmedNote),
                idempotencyKey: 'drawer_operation:$operationId',
                createdBy: Value(userId),
                shiftId: Value(shiftId),
                occurredAt: now,
              ),
            );
        await AuditEventWriter(_database).record(
          organizationId: organizationId,
          branchId: current.branchId,
          actorUserId: userId,
          action: type == DrawerOperationType.payIn
              ? 'DRAWER_PAY_IN'
              : 'DRAWER_PAY_OUT',
          entityType: 'drawer_operation',
          entityId: operationId,
          referenceType: 'cash_shift',
          referenceId: shiftId,
          occurredAt: now,
          details: {'amount_minor': amountMinor},
        );
        await _syncOutbox.enqueue(
          organizationId: organizationId,
          entityType: 'drawer_operation',
          entityId: operationId,
          operation: SyncOperation.upsert,
          payload: {
            'id': operationId,
            'shift_id': shiftId,
            'type': type.code,
            'amount_minor': amountMinor,
            'created_at': now.toIso8601String(),
          },
          baseVersion: 0,
          localVersion: 1,
          deviceId: deviceId,
          userId: userId,
        );
      });
      return const Success(null);
    } on BranchAccessException catch (error) {
      return FailureResult(error.toFailure());
    } on _ShiftRuleException catch (error) {
      return FailureResult(ValidationFailure(error.message));
    } on StateError catch (error) {
      return FailureResult(ValidationFailure(error.message));
    } catch (error, stack) {
      AppLogger.error(
        'Drawer operation failed',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(
        DatabaseFailure('Could not record the drawer operation.'),
      );
    }
  }

  @override
  Future<Result<ShiftSummary>> closeShift({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String shiftId,
    required int countedCashMinor,
    String? notes,
  }) async {
    if (countedCashMinor < 0) {
      return const FailureResult(
        ValidationFailure('Counted cash cannot be negative.'),
      );
    }
    try {
      final shift = await _loadShift(organizationId, shiftId);
      await _branchAccess.require(
        userId: userId,
        organizationId: organizationId,
        branchId: shift.branchId,
        action: 'close shifts in this branch',
      );
      final canManage = await PermissionCheck(_database).has(
        userId: userId,
        organizationId: organizationId,
        permissionCode: ZxPermission.manageShifts.code,
      );
      if (shift.cashierId != userId && !canManage) {
        return const FailureResult(
          PermissionFailure(
            'Only the opener or a manager can close this shift.',
          ),
        );
      }
      final settings = await _settings.read(organizationId);
      final trimmedNotes = _nullableTrim(notes);
      final now = DateTime.now();
      final summary = await _database.transaction<ShiftSummary>(() async {
        final current = await _loadShift(organizationId, shiftId);
        if (current.status != 'open') {
          throw const _ShiftRuleException('This shift is already closed.');
        }
        final rows =
            await _breakdownQuery(current, settings.sharedCashDrawer).get();
        final expected = _mapBreakdown(current, rows.first).expectedCashMinor;
        final variance = countedCashMinor - expected;
        final tolerance = settings.cashVarianceToleranceMinor;
        if (variance.abs() > tolerance && trimmedNotes == null) {
          throw const _ShiftRuleException(
            'A note is required when the variance exceeds the tolerance.',
          );
        }
        await (_database.update(_database.cashShifts)
              ..where((row) => row.id.equals(shiftId)))
            .write(
          CashShiftsCompanion(
            status: const Value('closed'),
            countedCashMinor: Value(countedCashMinor),
            expectedCashMinor: Value(expected),
            varianceMinor: Value(variance),
            toleranceMinorSnapshot: Value(tolerance),
            blindClose: Value(settings.blindDrawerClose),
            closedAt: Value(now),
            closedBy: Value(userId),
            closeNotes: Value(trimmedNotes),
            updatedAt: Value(now),
            version: Value(current.version + 1),
          ),
        );
        await AuditEventWriter(_database).record(
          organizationId: organizationId,
          branchId: current.branchId,
          actorUserId: userId,
          action: 'SHIFT_CLOSE',
          entityType: 'cash_shift',
          entityId: shiftId,
          occurredAt: now,
          details: {
            'counted_minor': countedCashMinor,
            'expected_minor': expected,
            'variance_minor': variance,
            'tolerance_minor': tolerance,
            'over_tolerance': variance.abs() > tolerance,
          },
        );
        await _syncOutbox.enqueue(
          organizationId: organizationId,
          entityType: 'cash_shift',
          entityId: shiftId,
          operation: SyncOperation.upsert,
          payload: {
            'id': shiftId,
            'status': 'closed',
            'counted_cash_minor': countedCashMinor,
            'expected_cash_minor': expected,
            'variance_minor': variance,
            'closed_at': now.toIso8601String(),
          },
          baseVersion: current.version,
          localVersion: current.version + 1,
          deviceId: deviceId,
          userId: userId,
        );
        return _mapSummary(
          await (_database.select(_database.cashShifts)
                ..where((row) => row.id.equals(shiftId)))
              .getSingle(),
          cashierName: await _displayName(current.cashierId),
          closedByName: await _displayName(userId),
        );
      });
      return Success(summary);
    } on BranchAccessException catch (error) {
      return FailureResult(error.toFailure());
    } on _ShiftRuleException catch (error) {
      return FailureResult(ValidationFailure(error.message));
    } on StateError catch (error) {
      return FailureResult(ValidationFailure(error.message));
    } catch (error, stack) {
      AppLogger.error('Shift close failed', error: error, stackTrace: stack);
      return const FailureResult(
        DatabaseFailure('Could not close the shift.'),
      );
    }
  }

  @override
  Future<Result<void>> forceCloseShift({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String shiftId,
    required String reason,
  }) async {
    final trimmedReason = _nullableTrim(reason);
    if (trimmedReason == null) {
      return const FailureResult(
        ValidationFailure('A reason is required to force close a shift.'),
      );
    }
    try {
      final shift = await _loadShift(organizationId, shiftId);
      if (!await PermissionCheck(_database).has(
        userId: userId,
        organizationId: organizationId,
        permissionCode: ZxPermission.manageShifts.code,
      )) {
        return const FailureResult(
          PermissionFailure('You are not allowed to force close shifts.'),
        );
      }
      await _branchAccess.require(
        userId: userId,
        organizationId: organizationId,
        branchId: shift.branchId,
        action: 'close shifts in this branch',
      );
      final settings = await _settings.read(organizationId);
      final now = DateTime.now();
      await _database.transaction(() async {
        final current = await _loadShift(organizationId, shiftId);
        if (current.status != 'open') {
          throw const _ShiftRuleException('This shift is already closed.');
        }
        final rows =
            await _breakdownQuery(current, settings.sharedCashDrawer).get();
        final expected = _mapBreakdown(current, rows.first).expectedCashMinor;
        await (_database.update(_database.cashShifts)
              ..where((row) => row.id.equals(shiftId)))
            .write(
          CashShiftsCompanion(
            status: const Value('force_closed'),
            expectedCashMinor: Value(expected),
            toleranceMinorSnapshot: Value(settings.cashVarianceToleranceMinor),
            closedAt: Value(now),
            closedBy: Value(userId),
            forceCloseReason: Value(trimmedReason),
            updatedAt: Value(now),
            version: Value(current.version + 1),
          ),
        );
        await AuditEventWriter(_database).record(
          organizationId: organizationId,
          branchId: current.branchId,
          actorUserId: userId,
          action: 'SHIFT_FORCE_CLOSE',
          entityType: 'cash_shift',
          entityId: shiftId,
          occurredAt: now,
          details: {'expected_minor': expected},
        );
        await _syncOutbox.enqueue(
          organizationId: organizationId,
          entityType: 'cash_shift',
          entityId: shiftId,
          operation: SyncOperation.upsert,
          payload: {
            'id': shiftId,
            'status': 'force_closed',
            'expected_cash_minor': expected,
            'closed_at': now.toIso8601String(),
          },
          baseVersion: current.version,
          localVersion: current.version + 1,
          deviceId: deviceId,
          userId: userId,
        );
      });
      return const Success(null);
    } on BranchAccessException catch (error) {
      return FailureResult(error.toFailure());
    } on _ShiftRuleException catch (error) {
      return FailureResult(ValidationFailure(error.message));
    } on StateError catch (error) {
      return FailureResult(ValidationFailure(error.message));
    } catch (error, stack) {
      AppLogger.error(
        'Shift force close failed',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(
        DatabaseFailure('Could not force close the shift.'),
      );
    }
  }

  @override
  Stream<List<ShiftSummary>> watchShiftHistory({
    required String organizationId,
    required String callerUserId,
    String? branchId,
    String? cashierId,
    ShiftStatus? status,
    DateTime? from,
    DateTime? through,
    int limit = 50,
    int offset = 0,
  }) {
    if (limit <= 0 || offset < 0) {
      throw ArgumentError('Shift history pagination values are invalid.');
    }
    // Cashiers without manage_shifts may only read their own history, even
    // when the caller passes a different cashierId filter.
    return Stream.fromFuture(
      PermissionCheck(_database).has(
        userId: callerUserId,
        organizationId: organizationId,
        permissionCode: ZxPermission.manageShifts.code,
      ),
    ).asyncExpand((canManage) {
      final effectiveCashierId = canManage ? cashierId : callerUserId;
      return _historyQuery(
        organizationId: organizationId,
        branchId: branchId,
        cashierId: effectiveCashierId,
        status: status,
        from: from,
        through: through,
        limit: limit,
        offset: offset,
      );
    });
  }

  Stream<List<ShiftSummary>> _historyQuery({
    required String organizationId,
    String? branchId,
    String? cashierId,
    ShiftStatus? status,
    DateTime? from,
    DateTime? through,
    required int limit,
    required int offset,
  }) {
    final closedBy = _database.users.createAlias('closed_by_user');
    final query = _database.select(_database.cashShifts).join([
      innerJoin(
        _database.users,
        _database.users.id.equalsExp(_database.cashShifts.cashierId),
      ),
      leftOuterJoin(
        closedBy,
        closedBy.id.equalsExp(_database.cashShifts.closedBy),
      ),
    ])
      ..where(
        _database.cashShifts.organizationId.equals(organizationId) &
            _database.cashShifts.deletedAt.isNull(),
      )
      ..orderBy([OrderingTerm.desc(_database.cashShifts.openedAt)])
      ..limit(limit, offset: offset);
    if (branchId != null) {
      query.where(_database.cashShifts.branchId.equals(branchId));
    }
    if (cashierId != null) {
      query.where(_database.cashShifts.cashierId.equals(cashierId));
    }
    if (status != null) {
      query.where(_database.cashShifts.status.equals(status.code));
    }
    if (from != null) {
      query.where(_database.cashShifts.openedAt.isBiggerOrEqualValue(from));
    }
    if (through != null) {
      query.where(_database.cashShifts.openedAt.isSmallerThanValue(through));
    }
    return query.watch().map(
          (rows) => [
            for (final row in rows)
              _mapSummary(
                row.readTable(_database.cashShifts),
                cashierName: row.readTable(_database.users).displayName,
                closedByName: row.readTableOrNull(closedBy)?.displayName,
              ),
          ],
        );
  }

  @override
  Future<bool> hasOpenShift({
    required String organizationId,
    required String userId,
  }) async {
    final shift = await (_database.select(_database.cashShifts)
          ..where(
            (row) =>
                row.organizationId.equals(organizationId) &
                row.cashierId.equals(userId) &
                row.status.equals('open') &
                row.deletedAt.isNull(),
          )
          ..limit(1))
        .getSingleOrNull();
    return shift != null;
  }

  Future<CashShiftRow> _loadShift(String organizationId, String shiftId) async {
    final shift = await (_database.select(_database.cashShifts)
          ..where(
            (row) =>
                row.id.equals(shiftId) &
                row.organizationId.equals(organizationId) &
                row.deletedAt.isNull(),
          ))
        .getSingleOrNull();
    if (shift == null) {
      throw const _ShiftRuleException('Shift not found.');
    }
    return shift;
  }

  Future<String> _displayName(String userId) async {
    final user = await (_database.select(_database.users)
          ..where((row) => row.id.equals(userId)))
        .getSingleOrNull();
    return user?.displayName ?? '';
  }

  ShiftSummary _mapSummary(
    CashShiftRow row, {
    required String cashierName,
    String? closedByName,
  }) =>
      ShiftSummary(
        id: row.id,
        branchId: row.branchId,
        cashierId: row.cashierId,
        cashierName: cashierName,
        status: ShiftStatus.fromCode(row.status),
        openingFloatMinor: row.openingFloatMinor,
        toleranceMinorSnapshot: row.toleranceMinorSnapshot,
        blindClose: row.blindClose,
        openedAt: row.openedAt,
        countedCashMinor: row.countedCashMinor,
        expectedCashMinor: row.expectedCashMinor,
        varianceMinor: row.varianceMinor,
        closedAt: row.closedAt,
        closedByName: closedByName,
        notes: row.notes,
        closeNotes: row.closeNotes,
        forceCloseReason: row.forceCloseReason,
      );

  String? _nullableTrim(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }
}

class _ShiftRuleException implements Exception {
  const _ShiftRuleException(this.message);
  final String message;
}
