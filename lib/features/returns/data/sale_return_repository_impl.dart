import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/permissions/branch_access.dart';
import '../../../core/utils/result.dart';
import '../../inventory/domain/entities/inventory_entities.dart';
import '../../inventory/domain/services/stock_rules.dart';
import '../../sales/domain/services/sale_rules.dart';
import '../../shifts/domain/services/shift_attribution.dart';
import '../domain/entities/sale_return_entities.dart';
import '../domain/repositories/sale_return_repository.dart';

int _netLineBeforeTax(SaleItemRow item) {
  final value =
      item.lineTotalMinor - item.lineDiscountMinor - item.promotionSavingMinor;
  return value < 0 ? 0 : value;
}

class SaleReturnRepositoryImpl implements SaleReturnRepository {
  SaleReturnRepositoryImpl(this._database);

  final AppDatabase _database;
  final Uuid _uuid = const Uuid();

  BranchAccess get _branchAccess => BranchAccess(_database);

  @override
  Future<ReturnableSale?> returnableSale({
    required String organizationId,
    required String saleId,
  }) async {
    final sale = await (_database.select(_database.sales)
          ..where(
            (row) =>
                row.id.equals(saleId) &
                row.organizationId.equals(organizationId),
          ))
        .getSingleOrNull();
    if (sale == null) return null;
    final items = await (_database.select(_database.saleItems)
          ..where((row) => row.saleId.equals(saleId)))
        .get();
    final result = <ReturnableSaleLine>[];
    for (final item in items) {
      final returned = await _returnedQuantity(item.id);
      result.add(
        ReturnableSaleLine(
          saleItemId: item.id,
          variantId: item.productVariantId,
          displayName:
              item.variantName == null || item.variantName!.trim().isEmpty
                  ? item.productName
                  : '${item.productName} · ${item.variantName}',
          sku: item.sku,
          soldQuantity: item.quantity,
          returnedQuantity: returned,
          unitPriceMinor: item.unitPriceMinor,
        ),
      );
    }
    return ReturnableSale(
      saleId: sale.id,
      receiptNumber: sale.receiptNumber,
      branchId: sale.branchId,
      totalMinor: sale.totalMinor,
      completedAt: sale.completedAt,
      lines: result,
    );
  }

  @override
  Future<Result<CompletedSaleReturn>> completeCashReturn({
    required String organizationId,
    required String userId,
    required String deviceId,
    required SaleReturnDraft draft,
  }) async {
    if (draft.lines.isEmpty) {
      return const FailureResult(
        ValidationFailure('Select at least one item.'),
      );
    }
    if (draft.reason.trim().isEmpty) {
      return const FailureResult(
        ValidationFailure('A return reason is required.'),
      );
    }
    if (draft.idempotencyKey.trim().isEmpty) {
      return const FailureResult(
        ValidationFailure('Return operation identifier is missing.'),
      );
    }
    if (draft.lines.map((line) => line.saleItemId).toSet().length !=
        draft.lines.length) {
      return const FailureResult(
        ValidationFailure('A sale item can appear only once.'),
      );
    }

    try {
      final sale = await (_database.select(_database.sales)
            ..where(
              (row) =>
                  row.id.equals(draft.saleId) &
                  row.organizationId.equals(organizationId),
            ))
          .getSingleOrNull();
      if (sale == null) throw const _ReturnRuleException('Sale was not found.');

      // The branch comes from the stored sale, never from the draft. Checked
      // before the idempotency lookup so a retry cannot be used to read a
      // return from a branch the caller is not assigned to.
      await _branchAccess.require(
        userId: userId,
        organizationId: organizationId,
        branchId: sale.branchId,
        action: 'refund sales from this branch',
      );

      final duplicate = await _returnByKey(draft.idempotencyKey);
      if (duplicate != null) return Success(_mapCompleted(duplicate));

      if (sale.status != 'completed' && sale.status != 'partially_returned') {
        throw const _ReturnRuleException('This sale cannot be returned.');
      }

      final saleItems = await (_database.select(_database.saleItems)
            ..where((row) => row.saleId.equals(draft.saleId)))
          .get();
      final saleItemsById = {for (final item in saleItems) item.id: item};
      final taxShares = SaleRules.allocateAmountToLines(
        lineTotalsMinor: [
          for (final item in saleItems) _netLineBeforeTax(item),
        ],
        amountMinor: sale.taxMinor,
      );
      final taxByItemId = <String, int>{
        for (var index = 0; index < saleItems.length; index++)
          saleItems[index].id: taxShares[index],
      };
      final checked = <_CheckedReturnLine>[];
      var refundMinor = 0;
      var taxRefundMinor = 0;
      for (final line in draft.lines) {
        if (line.quantity <= 0) {
          throw const _ReturnRuleException(
            'Return quantities must be greater than zero.',
          );
        }
        final item = saleItemsById[line.saleItemId];
        if (item == null) {
          throw const _ReturnRuleException(
            'A selected sale item was not found.',
          );
        }
        final alreadyReturned = await _returnedQuantity(item.id);
        if (alreadyReturned + line.quantity > item.quantity) {
          throw _ReturnRuleException(
            'Return quantity exceeds the remaining quantity for ${item.productName}.',
          );
        }
        final lineNetBeforeTax = _netLineBeforeTax(item);
        final netLineTotal = lineNetBeforeTax + taxByItemId[item.id]!;
        final previouslyReturnedRefund = SaleRules.amountForQuantity(
          totalMinor: netLineTotal,
          totalQuantity: item.quantity,
          quantity: alreadyReturned,
        );
        final totalReturnedRefund = SaleRules.amountForQuantity(
          totalMinor: netLineTotal,
          totalQuantity: item.quantity,
          quantity: alreadyReturned + line.quantity,
        );
        final lineRefund = totalReturnedRefund - previouslyReturnedRefund;
        final previouslyReturnedNet = SaleRules.amountForQuantity(
          totalMinor: lineNetBeforeTax,
          totalQuantity: item.quantity,
          quantity: alreadyReturned,
        );
        final totalReturnedNet = SaleRules.amountForQuantity(
          totalMinor: lineNetBeforeTax,
          totalQuantity: item.quantity,
          quantity: alreadyReturned + line.quantity,
        );
        final lineTaxRefund =
            lineRefund - (totalReturnedNet - previouslyReturnedNet);
        refundMinor += lineRefund;
        taxRefundMinor += lineTaxRefund;
        checked.add(
          _CheckedReturnLine(
            item: item,
            draft: line,
            refundMinor: lineRefund,
            taxRefundMinor: lineTaxRefund,
          ),
        );
      }
      final previouslyRefunded = await _refundedForSale(draft.saleId);
      if (previouslyRefunded + refundMinor > sale.totalMinor) {
        throw const _ReturnRuleException('Refund exceeds the sale total.');
      }

      final id = _uuid.v4();
      final now = DateTime.now();
      final number = _documentNumber(now, id);
      await _database.transaction(() async {
        await _branchAccess.require(
          userId: userId,
          organizationId: organizationId,
          branchId: sale.branchId,
          action: 'refund sales from this branch',
        );
        final inTransaction = await _returnByKey(draft.idempotencyKey);
        if (inTransaction != null) return;
        await _database.requireAccountingPeriodOpen(
          organizationId: organizationId,
          occurredAt: now,
        );
        final shiftId = await ShiftAttribution(_database).openShiftIdFor(
          organizationId: organizationId,
          branchId: sale.branchId,
          userId: userId,
          at: now,
        );

        await _database.into(_database.saleReturns).insert(
              SaleReturnsCompanion.insert(
                id: id,
                organizationId: organizationId,
                branchId: sale.branchId,
                saleId: sale.id,
                returnNumber: number,
                refundMinor: refundMinor,
                taxRefundMinor: Value(taxRefundMinor),
                reason: draft.reason.trim(),
                note: Value(_nullableTrim(draft.note)),
                idempotencyKey: draft.idempotencyKey,
                createdBy: userId,
                deviceId: Value(deviceId),
                shiftId: Value(shiftId),
                completedAt: Value(now),
                createdAt: Value(now),
              ),
            );

        for (var index = 0; index < checked.length; index++) {
          final line = checked[index];
          await _database.into(_database.saleReturnItems).insert(
                SaleReturnItemsCompanion.insert(
                  id: _uuid.v4(),
                  saleReturnId: id,
                  saleItemId: line.item.id,
                  quantity: line.draft.quantity,
                  refundMinor: line.refundMinor,
                  restockable: line.draft.restockable,
                  condition: Value(_nullableTrim(line.draft.condition)),
                ),
              );
          if (line.draft.restockable) {
            await _restock(
              organizationId: organizationId,
              branchId: sale.branchId,
              userId: userId,
              deviceId: deviceId,
              returnId: id,
              item: line.item,
              quantity: line.draft.quantity,
              lineIndex: index,
              now: now,
            );
          }
        }

        await _database.into(_database.refunds).insert(
              RefundsCompanion.insert(
                id: _uuid.v4(),
                saleReturnId: id,
                amountMinor: refundMinor,
                createdBy: userId,
                refundedAt: Value(now),
              ),
            );
        await _database.into(_database.financialTransactions).insert(
              FinancialTransactionsCompanion.insert(
                id: _uuid.v4(),
                organizationId: organizationId,
                branchId: Value(sale.branchId),
                transactionType: 'customer_refund',
                referenceType: const Value('sale_return'),
                referenceId: Value(id),
                amountMinor: -refundMinor,
                paymentMethod: const Value('cash'),
                idempotencyKey: 'sale_return:$id:refund',
                createdBy: Value(userId),
                shiftId: Value(shiftId),
                occurredAt: now,
              ),
            );

        final allItems = await (_database.select(_database.saleItems)
              ..where((row) => row.saleId.equals(sale.id)))
            .get();
        var fullyReturned = true;
        for (final item in allItems) {
          final returned = await _returnedQuantity(item.id);
          if (returned < item.quantity) fullyReturned = false;
        }
        await (_database.update(_database.sales)
              ..where((row) => row.id.equals(sale.id)))
            .write(
          SalesCompanion(
            status: Value(fullyReturned ? 'returned' : 'partially_returned'),
            updatedAt: Value(now),
            version: Value(sale.version + 1),
          ),
        );
      });

      final created = await _returnByKey(draft.idempotencyKey);
      return Success(_mapCompleted(created!));
    } on BranchAccessException catch (error) {
      return FailureResult(error.toFailure());
    } on _ReturnRuleException catch (error) {
      return FailureResult(ValidationFailure(error.message));
    } on StateError catch (error) {
      return FailureResult(ValidationFailure(error.message));
    } catch (error, stack) {
      AppLogger.error('Sale return failed', error: error, stackTrace: stack);
      return const FailureResult(
        DatabaseFailure('Could not complete return. No refund was recorded.'),
      );
    }
  }

  Future<void> _restock({
    required String organizationId,
    required String branchId,
    required String userId,
    required String deviceId,
    required String returnId,
    required SaleItemRow item,
    required int quantity,
    required int lineIndex,
    required DateTime now,
  }) async {
    final level = await (_database.select(_database.inventoryLevels)
          ..where(
            (row) =>
                row.branchId.equals(branchId) &
                row.productVariantId.equals(item.productVariantId),
          ))
        .getSingleOrNull();
    final current = level?.quantityOnHand ?? 0;
    final next = StockRules.quantityAfter(
      currentQuantity: current,
      quantityDelta: quantity,
    );
    if (level == null) {
      await _database.into(_database.inventoryLevels).insert(
            InventoryLevelsCompanion.insert(
              id: _uuid.v4(),
              organizationId: organizationId,
              branchId: branchId,
              productVariantId: item.productVariantId,
              quantityOnHand: Value(next),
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
            branchId: branchId,
            productVariantId: item.productVariantId,
            movementType: StockMovementType.customerReturn.code,
            quantityDelta: quantity,
            quantityAfter: next,
            referenceType: const Value('sale_return'),
            referenceId: Value(returnId),
            reason: const Value('Customer return'),
            createdBy: Value(userId),
            deviceId: Value(deviceId),
            idempotencyKey: Value('sale-return:$returnId:item:$lineIndex'),
            createdAt: Value(now),
          ),
        );
  }

  Future<int> _returnedQuantity(String saleItemId) async {
    final rows = await (_database.select(_database.saleReturnItems)
          ..where((row) => row.saleItemId.equals(saleItemId)))
        .get();
    var quantity = 0;
    for (final row in rows) {
      quantity += row.quantity;
    }
    return quantity;
  }

  Future<int> _refundedForSale(String saleId) async {
    final query = _database.select(_database.saleReturns).join([
      innerJoin(
        _database.refunds,
        _database.refunds.saleReturnId.equalsExp(_database.saleReturns.id),
      ),
    ])
      ..where(_database.saleReturns.saleId.equals(saleId));
    final rows = await query.get();
    var amountMinor = 0;
    for (final row in rows) {
      amountMinor += row.readTable(_database.refunds).amountMinor;
    }
    return amountMinor;
  }

  Future<SaleReturnRow?> _returnByKey(String key) =>
      (_database.select(_database.saleReturns)
            ..where((row) => row.idempotencyKey.equals(key)))
          .getSingleOrNull();

  CompletedSaleReturn _mapCompleted(SaleReturnRow row) => CompletedSaleReturn(
        id: row.id,
        returnNumber: row.returnNumber,
        refundMinor: row.refundMinor,
        completedAt: row.completedAt,
      );

  String _documentNumber(DateTime now, String id) =>
      'RT-${now.year}${now.month.toString().padLeft(2, '0')}'
      '${now.day.toString().padLeft(2, '0')}-${id.substring(0, 6).toUpperCase()}';

  String? _nullableTrim(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }
}

class _CheckedReturnLine {
  const _CheckedReturnLine({
    required this.item,
    required this.draft,
    required this.refundMinor,
    required this.taxRefundMinor,
  });

  final SaleItemRow item;
  final SaleReturnLineDraft draft;
  final int refundMinor;
  final int taxRefundMinor;
}

class _ReturnRuleException implements Exception {
  const _ReturnRuleException(this.message);
  final String message;
}
