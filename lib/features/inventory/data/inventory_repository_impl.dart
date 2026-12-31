import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/permissions/branch_access.dart';
import '../../../core/utils/result.dart';
import '../domain/entities/inventory_entities.dart';
import '../domain/repositories/inventory_repository.dart';
import '../domain/services/stock_rules.dart';

class InventoryRepositoryImpl implements InventoryRepository {
  InventoryRepositoryImpl(this._database);

  final AppDatabase _database;
  final Uuid _uuid = const Uuid();

  BranchAccess get _branchAccess => BranchAccess(_database);

  @override
  Stream<List<InventoryItem>> watchInventory({
    required String organizationId,
    required String branchId,
    String query = '',
    bool lowStockOnly = false,
  }) {
    final select = _database.select(_database.productVariants).join([
      innerJoin(
        _database.products,
        _database.products.id.equalsExp(_database.productVariants.productId),
      ),
      innerJoin(
        _database.units,
        _database.units.id.equalsExp(_database.products.unitId),
      ),
      leftOuterJoin(
        _database.barcodes,
        _database.barcodes.productVariantId
                .equalsExp(_database.productVariants.id) &
            _database.barcodes.isPrimary.equals(true) &
            _database.barcodes.deletedAt.isNull(),
      ),
      leftOuterJoin(
        _database.inventoryLevels,
        _database.inventoryLevels.productVariantId
                .equalsExp(_database.productVariants.id) &
            _database.inventoryLevels.branchId.equals(branchId),
      ),
    ])
      ..where(
        _database.productVariants.organizationId.equals(organizationId) &
            _database.productVariants.isActive.equals(true) &
            _database.productVariants.deletedAt.isNull() &
            _database.products.isActive.equals(true) &
            _database.products.deletedAt.isNull(),
      )
      ..orderBy([
        OrderingTerm.asc(_database.products.name),
        OrderingTerm.asc(_database.productVariants.sku),
      ]);

    final normalized = query.trim();
    if (normalized.isNotEmpty) {
      select.where(
        _database.products.name.contains(normalized) |
            _database.productVariants.name.contains(normalized) |
            _database.productVariants.sku.contains(normalized) |
            _database.barcodes.code.contains(normalized),
      );
    }
    return select.watch().map((rows) {
      final items = <InventoryItem>[];
      for (final result in rows) {
        final product = result.readTable(_database.products);
        final variant = result.readTable(_database.productVariants);
        final barcode = result.readTableOrNull(_database.barcodes);
        final level = result.readTableOrNull(_database.inventoryLevels);
        final item = InventoryItem(
          variantId: variant.id,
          productId: product.id,
          productName: product.name,
          variantName: variant.name,
          sku: variant.sku,
          barcode: barcode?.code,
          unitSymbol: result.readTable(_database.units).symbol,
          quantityOnHand: level?.quantityOnHand ?? 0,
          lowStockThreshold: variant.lowStockThreshold,
          costPriceMinor: variant.costPriceMinor,
          sellingPriceMinor: variant.sellingPriceMinor,
          hasExpiry: variant.hasExpiry,
          expiryDate: variant.expiryDate,
        );
        if (!lowStockOnly || item.isLowStock) items.add(item);
      }
      return items;
    });
  }

  @override
  Stream<List<StockMovementDetail>> watchMovements({
    required String organizationId,
    String? branchId,
    String? variantId,
    StockMovementType? type,
  }) {
    final select = _database.select(_database.stockMovements).join([
      innerJoin(
        _database.productVariants,
        _database.productVariants.id
            .equalsExp(_database.stockMovements.productVariantId),
      ),
      innerJoin(
        _database.products,
        _database.products.id.equalsExp(_database.productVariants.productId),
      ),
      innerJoin(
        _database.branches,
        _database.branches.id.equalsExp(_database.stockMovements.branchId),
      ),
      leftOuterJoin(
        _database.users,
        _database.users.id.equalsExp(_database.stockMovements.createdBy),
      ),
    ])
      ..where(_database.stockMovements.organizationId.equals(organizationId))
      ..orderBy([OrderingTerm.desc(_database.stockMovements.createdAt)])
      ..limit(500);

    if (branchId != null) {
      select.where(_database.stockMovements.branchId.equals(branchId));
    }
    if (variantId != null) {
      select.where(_database.stockMovements.productVariantId.equals(variantId));
    }
    if (type != null) {
      select.where(_database.stockMovements.movementType.equals(type.code));
    }

    return select.watch().map(
          (rows) => rows.map((result) {
            final movement = result.readTable(_database.stockMovements);
            final variant = result.readTable(_database.productVariants);
            final product = result.readTable(_database.products);
            return StockMovementDetail(
              id: movement.id,
              branchId: movement.branchId,
              branchName: result.readTable(_database.branches).name,
              variantId: movement.productVariantId,
              productName: product.name,
              variantName: variant.name,
              sku: variant.sku,
              type: StockMovementType.fromCode(movement.movementType),
              quantityDelta: movement.quantityDelta,
              quantityAfter: movement.quantityAfter,
              referenceType: movement.referenceType,
              referenceId: movement.referenceId,
              reason: movement.reason,
              reasonCode: movement.reasonCode,
              note: movement.note,
              createdByName:
                  result.readTableOrNull(_database.users)?.displayName,
              createdAt: movement.createdAt,
            );
          }).toList(),
        );
  }

  @override
  Stream<List<InventoryBranch>> watchBranches(String organizationId) =>
      (_database.select(_database.branches)
            ..where(
              (branch) =>
                  branch.organizationId.equals(organizationId) &
                  branch.isActive.equals(true) &
                  branch.deletedAt.isNull(),
            )
            ..orderBy([
              (branch) => OrderingTerm.desc(branch.isMain),
              (branch) => OrderingTerm.asc(branch.name),
            ]))
          .watch()
          .map(
            (rows) => rows
                .map(
                  (row) => InventoryBranch(
                    id: row.id,
                    name: row.name,
                    isMain: row.isMain,
                  ),
                )
                .toList(),
          );

  @override
  Future<Result<String>> applyAdjustment({
    required String organizationId,
    required String userId,
    required String deviceId,
    required StockAdjustmentDraft draft,
  }) async {
    final reason = draft.reason.trim();
    if (reason.isEmpty) {
      return const FailureResult(
        ValidationFailure('An adjustment reason is required.'),
      );
    }
    final reasonCode = draft.reasonCode?.trim();
    if (reasonCode != null && reasonCode.isNotEmpty) {
      final valid = StockAdjustmentReasonCode.values
          .any((value) => value.code == reasonCode);
      if (!valid) {
        return const FailureResult(
          ValidationFailure('Choose a valid adjustment reason code.'),
        );
      }
      if (reasonCode == StockAdjustmentReasonCode.other.code &&
          (draft.note ?? '').trim().isEmpty) {
        return const FailureResult(
          ValidationFailure('A note is required when the reason is Other.'),
        );
      }
    }
    if (draft.countedQuantity < 0) {
      return const FailureResult(
        ValidationFailure('Counted stock cannot be negative.'),
      );
    }

    try {
      await _validateBranch(organizationId, draft.branchId);
      await _validateVariant(organizationId, draft.variantId);
      final adjustmentId = _uuid.v4();
      final resolvedReasonCode =
          reasonCode == null || reasonCode.isEmpty ? 'other' : reasonCode;

      await _database.transaction(() async {
        await _branchAccess.require(
          userId: userId,
          organizationId: organizationId,
          branchId: draft.branchId,
          action: 'adjust stock in this branch',
        );
        final current = await _currentQuantity(draft.branchId, draft.variantId);
        final delta = StockRules.adjustmentDelta(
          currentQuantity: current,
          countedQuantity: draft.countedQuantity,
        );
        if (delta == 0) {
          throw const _InventoryRuleException(
            'The counted quantity already matches current stock.',
          );
        }

        await _database.into(_database.stockAdjustments).insert(
              StockAdjustmentsCompanion.insert(
                id: adjustmentId,
                organizationId: organizationId,
                branchId: draft.branchId,
                reason: reason,
                reasonCode: Value(resolvedReasonCode),
                note: Value(_nullableTrim(draft.note)),
                createdBy: Value(userId),
              ),
            );
        await _database.into(_database.stockAdjustmentItems).insert(
              StockAdjustmentItemsCompanion.insert(
                id: _uuid.v4(),
                adjustmentId: adjustmentId,
                productVariantId: draft.variantId,
                previousQuantity: current,
                countedQuantity: draft.countedQuantity,
                quantityDelta: delta,
              ),
            );
        await _applyMovement(
          organizationId: organizationId,
          branchId: draft.branchId,
          variantId: draft.variantId,
          type: delta > 0
              ? StockMovementType.adjustmentIncrease
              : StockMovementType.adjustmentDecrease,
          quantityDelta: delta,
          referenceType: 'stock_adjustment',
          referenceId: adjustmentId,
          reason: reason,
          reasonCode: resolvedReasonCode,
          note: draft.note,
          userId: userId,
          deviceId: deviceId,
          idempotencyKey: 'adjustment:$adjustmentId:${draft.variantId}',
        );
      });
      return Success(adjustmentId);
    } on BranchAccessException catch (error) {
      return FailureResult(error.toFailure());
    } on _InventoryRuleException catch (error) {
      return FailureResult(ValidationFailure(error.message));
    } on ArgumentError catch (error) {
      return FailureResult(ValidationFailure(error.message.toString()));
    } catch (error, stack) {
      AppLogger.error(
        'Stock adjustment failed',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(
        DatabaseFailure('Could not save the stock adjustment.'),
      );
    }
  }

  @override
  Future<Result<String>> transferStock({
    required String organizationId,
    required String userId,
    required String deviceId,
    required StockTransferDraft draft,
  }) async {
    if (draft.sourceBranchId == draft.destinationBranchId) {
      return const FailureResult(
        ValidationFailure('Choose two different branches.'),
      );
    }
    if (draft.lines.isEmpty) {
      return const FailureResult(
        ValidationFailure('Add at least one item to the transfer.'),
      );
    }
    final uniqueVariants = draft.lines.map((line) => line.variantId).toSet();
    if (uniqueVariants.length != draft.lines.length) {
      return const FailureResult(
        ValidationFailure('A variant can appear only once in a transfer.'),
      );
    }
    for (final line in draft.lines) {
      if (line.quantity <= 0) {
        return const FailureResult(
          ValidationFailure('Transfer quantities must be greater than zero.'),
        );
      }
    }

    try {
      await _validateBranch(organizationId, draft.sourceBranchId);
      await _validateBranch(organizationId, draft.destinationBranchId);
      for (final line in draft.lines) {
        await _validateVariant(organizationId, line.variantId);
      }
      final transferId = _uuid.v4();

      await _database.transaction(() async {
        await _branchAccess.require(
          userId: userId,
          organizationId: organizationId,
          branchId: draft.sourceBranchId,
          action: 'transfer stock from this branch',
        );
        await _branchAccess.require(
          userId: userId,
          organizationId: organizationId,
          branchId: draft.destinationBranchId,
          action: 'transfer stock to this branch',
        );
        await _database.into(_database.stockTransfers).insert(
              StockTransfersCompanion.insert(
                id: transferId,
                organizationId: organizationId,
                sourceBranchId: draft.sourceBranchId,
                destinationBranchId: draft.destinationBranchId,
                note: Value(_nullableTrim(draft.note)),
                createdBy: Value(userId),
                completedAt: Value(DateTime.now()),
              ),
            );

        for (final line in draft.lines) {
          StockRules.validateTransferQuantity(line.quantity);
          final sourceQuantity =
              await _currentQuantity(draft.sourceBranchId, line.variantId);
          if (sourceQuantity < line.quantity) {
            throw _InventoryRuleException(
              'Insufficient stock for variant ${line.variantId}. '
              'Available: $sourceQuantity.',
            );
          }
          final itemId = _uuid.v4();
          await _database.into(_database.stockTransferItems).insert(
                StockTransferItemsCompanion.insert(
                  id: itemId,
                  transferId: transferId,
                  productVariantId: line.variantId,
                  quantity: line.quantity,
                ),
              );
          await _applyMovement(
            organizationId: organizationId,
            branchId: draft.sourceBranchId,
            variantId: line.variantId,
            type: StockMovementType.transferOut,
            quantityDelta: -line.quantity,
            referenceType: 'stock_transfer',
            referenceId: transferId,
            note: draft.note,
            userId: userId,
            deviceId: deviceId,
            idempotencyKey: 'transfer:$itemId:out',
          );
          await _applyMovement(
            organizationId: organizationId,
            branchId: draft.destinationBranchId,
            variantId: line.variantId,
            type: StockMovementType.transferIn,
            quantityDelta: line.quantity,
            referenceType: 'stock_transfer',
            referenceId: transferId,
            note: draft.note,
            userId: userId,
            deviceId: deviceId,
            idempotencyKey: 'transfer:$itemId:in',
          );
        }
      });
      return Success(transferId);
    } on BranchAccessException catch (error) {
      return FailureResult(error.toFailure());
    } on _InventoryRuleException catch (error) {
      return FailureResult(ValidationFailure(error.message));
    } on ArgumentError catch (error) {
      return FailureResult(ValidationFailure(error.message.toString()));
    } catch (error, stack) {
      AppLogger.error('Stock transfer failed', error: error, stackTrace: stack);
      return const FailureResult(
        DatabaseFailure('Could not complete the stock transfer.'),
      );
    }
  }

  @override
  Future<List<InventoryItem>> expiringStock({
    required String organizationId,
    required String branchId,
    int withinDays = 30,
  }) async {
    final items = await watchInventory(
      organizationId: organizationId,
      branchId: branchId,
    ).first;
    final cutoff = DateTime.now().add(Duration(days: withinDays));
    final cutoffDate = DateTime(cutoff.year, cutoff.month, cutoff.day + 1);
    return items.where((item) {
      if (!item.hasExpiry || item.expiryDate == null) return false;
      if (item.quantityOnHand <= 0) return false;
      return item.expiryDate!.isBefore(cutoffDate);
    }).toList()
      ..sort((a, b) => a.expiryDate!.compareTo(b.expiryDate!));
  }

  Future<void> _applyMovement({
    required String organizationId,
    required String branchId,
    required String variantId,
    required StockMovementType type,
    required int quantityDelta,
    required String referenceType,
    required String referenceId,
    required String userId,
    required String deviceId,
    required String idempotencyKey,
    String? reason,
    String reasonCode = 'other',
    String? note,
  }) async {
    final duplicate = await (_database.select(_database.stockMovements)
          ..where((movement) => movement.idempotencyKey.equals(idempotencyKey)))
        .getSingleOrNull();
    if (duplicate != null) return;

    final level = await (_database.select(_database.inventoryLevels)
          ..where(
            (inventory) =>
                inventory.branchId.equals(branchId) &
                inventory.productVariantId.equals(variantId),
          ))
        .getSingleOrNull();
    final current = level?.quantityOnHand ?? 0;
    final next = StockRules.quantityAfter(
      currentQuantity: current,
      quantityDelta: quantityDelta,
    );
    final now = DateTime.now();

    if (level == null) {
      await _database.into(_database.inventoryLevels).insert(
            InventoryLevelsCompanion.insert(
              id: _uuid.v4(),
              organizationId: organizationId,
              branchId: branchId,
              productVariantId: variantId,
              quantityOnHand: Value(next),
            ),
          );
    } else {
      await (_database.update(_database.inventoryLevels)
            ..where((inventory) => inventory.id.equals(level.id)))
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
            productVariantId: variantId,
            movementType: type.code,
            quantityDelta: quantityDelta,
            quantityAfter: next,
            referenceType: Value(referenceType),
            referenceId: Value(referenceId),
            reason: Value(_nullableTrim(reason)),
            reasonCode: Value(reasonCode),
            note: Value(_nullableTrim(note)),
            createdBy: Value(userId),
            deviceId: Value(deviceId),
            idempotencyKey: Value(idempotencyKey),
            createdAt: Value(now),
          ),
        );
  }

  Future<int> _currentQuantity(String branchId, String variantId) async {
    final row = await (_database.select(_database.inventoryLevels)
          ..where(
            (inventory) =>
                inventory.branchId.equals(branchId) &
                inventory.productVariantId.equals(variantId),
          ))
        .getSingleOrNull();
    return row?.quantityOnHand ?? 0;
  }

  Future<void> _validateBranch(String organizationId, String branchId) async {
    final branch = await (_database.select(_database.branches)
          ..where(
            (row) =>
                row.id.equals(branchId) &
                row.organizationId.equals(organizationId) &
                row.isActive.equals(true) &
                row.deletedAt.isNull(),
          ))
        .getSingleOrNull();
    if (branch == null) {
      throw const _InventoryRuleException(
        'The selected branch is not available for this business.',
      );
    }
  }

  Future<void> _validateVariant(String organizationId, String variantId) async {
    final variant = await (_database.select(_database.productVariants)
          ..where(
            (row) =>
                row.id.equals(variantId) &
                row.organizationId.equals(organizationId) &
                row.isActive.equals(true) &
                row.deletedAt.isNull(),
          ))
        .getSingleOrNull();
    if (variant == null) {
      throw const _InventoryRuleException(
        'The selected product variant is not available.',
      );
    }
  }

  String? _nullableTrim(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }
}

class _InventoryRuleException implements Exception {
  const _InventoryRuleException(this.message);
  final String message;
}
