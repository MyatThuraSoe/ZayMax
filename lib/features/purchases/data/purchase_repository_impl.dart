import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/audit/audit_event_writer.dart';
import '../../../core/database/app_database.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/permissions/branch_access.dart';
import '../../../core/permissions/permission_check.dart';
import '../../../core/permissions/permissions.dart';
import '../../../core/sync/data/device_identity.dart';
import '../../../core/sync/data/sync_outbox_repository_impl.dart';
import '../../../core/sync/data/sync_outbox_writer.dart';
import '../../../core/sync/domain/sync_entities.dart';
import '../../../core/utils/result.dart';
import '../../inventory/domain/entities/inventory_entities.dart';
import '../../inventory/domain/services/stock_rules.dart';
import '../domain/entities/purchase_entities.dart';
import '../domain/repositories/purchase_repository.dart';
import '../domain/services/purchase_rules.dart';

class PurchaseRepositoryImpl implements PurchaseRepository {
  PurchaseRepositoryImpl(this._database);

  final AppDatabase _database;
  final Uuid _uuid = const Uuid();

  BranchAccess get _branchAccess => BranchAccess(_database);
  PermissionCheck get _permissions => PermissionCheck(_database);

  @override
  Stream<List<SupplierSummary>> watchSuppliers({
    required String organizationId,
    String query = '',
    bool includeInactive = false,
  }) {
    final normalized = query.trim().toLowerCase();
    return _database
        .customSelect(
          '''
SELECT s.id, s.name, s.contact_name, s.phone, s.email, s.address, s.is_active,
       COALESCE(p.purchase_count, 0) AS purchase_count,
       COALESCE(p.total_purchased_minor, 0) AS total_purchased_minor,
       COALESCE(p.amount_paid_minor, 0) AS amount_paid_minor,
       COALESCE(r.returned_minor, 0) AS returned_minor
FROM suppliers s
LEFT JOIN (
  SELECT supplier_id, COUNT(*) AS purchase_count,
         SUM(total_minor) AS total_purchased_minor,
         SUM(amount_paid_minor) AS amount_paid_minor
  FROM purchases
  WHERE organization_id = ?
  GROUP BY supplier_id
) p ON p.supplier_id = s.id
LEFT JOIN (
  SELECT supplier_id, SUM(total_minor) AS returned_minor
  FROM supplier_returns
  WHERE organization_id = ?
  GROUP BY supplier_id
) r ON r.supplier_id = s.id
WHERE s.organization_id = ?
  AND (? = 1 OR (s.is_active = 1 AND s.deleted_at IS NULL))
ORDER BY s.is_active DESC, s.name
''',
          variables: [
            Variable.withString(organizationId),
            Variable.withString(organizationId),
            Variable.withString(organizationId),
            Variable.withInt(includeInactive ? 1 : 0),
          ],
          readsFrom: {
            _database.suppliers,
            _database.purchases,
            _database.supplierReturns,
          },
        )
        .watch()
        .map(
          (rows) => rows
              .map(
                (row) => SupplierSummary(
                  id: row.read<String>('id'),
                  name: row.read<String>('name'),
                  contactName: row.readNullable<String>('contact_name'),
                  phone: row.readNullable<String>('phone'),
                  email: row.readNullable<String>('email'),
                  address: row.readNullable<String>('address'),
                  isActive: row.read<bool>('is_active'),
                  purchaseCount: row.read<int>('purchase_count'),
                  totalPurchasedMinor: row.read<int>('total_purchased_minor'),
                  amountPaidMinor: row.read<int>('amount_paid_minor'),
                  returnedMinor: row.read<int>('returned_minor'),
                ),
              )
              .where(
                (row) =>
                    normalized.isEmpty ||
                    row.name.toLowerCase().contains(normalized) ||
                    (row.phone ?? '').toLowerCase().contains(normalized) ||
                    (row.contactName ?? '')
                        .toLowerCase()
                        .contains(normalized) ||
                    (row.email ?? '').toLowerCase().contains(normalized),
              )
              .toList(),
        );
  }

  @override
  Future<Result<String>> createSupplier({
    required String organizationId,
    required String userId,
    required String name,
    String? contactName,
    String? phone,
    String? email,
    String? address,
  }) async {
    final normalized = name.trim();
    if (normalized.isEmpty) {
      return const FailureResult(
        ValidationFailure('Supplier name is required.'),
      );
    }
    try {
      final allowed = await _permissions.has(
        userId: userId,
        organizationId: organizationId,
        permissionCode: ZxPermission.managePurchases.code,
      );
      if (!allowed) {
        return const FailureResult(
          PermissionFailure('You do not have permission to manage suppliers.'),
        );
      }
      final id = _uuid.v4();
      final now = DateTime.now();
      await _database.transaction(() async {
        await _database.into(_database.suppliers).insert(
              SuppliersCompanion.insert(
                id: id,
                organizationId: organizationId,
                name: normalized,
                contactName: Value(_nullableTrim(contactName)),
                phone: Value(_nullableTrim(phone)),
                email: Value(_nullableTrim(email)),
                address: Value(_nullableTrim(address)),
              ),
            );
        await AuditEventWriter(_database).record(
          organizationId: organizationId,
          branchId: null,
          actorUserId: userId,
          action: 'supplier.created',
          entityType: 'supplier',
          entityId: id,
          occurredAt: now,
        );
      });
      return Success(id);
    } catch (error, stack) {
      AppLogger.error(
        'Supplier creation failed',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(DatabaseFailure('Could not create supplier.'));
    }
  }

  @override
  Future<Result<void>> updateSupplier({
    required String organizationId,
    required String userId,
    required String supplierId,
    required String name,
    String? contactName,
    String? phone,
    String? email,
    String? address,
  }) async {
    final normalized = name.trim();
    if (normalized.isEmpty) {
      return const FailureResult(
        ValidationFailure('Supplier name is required.'),
      );
    }
    try {
      final allowed = await _permissions.has(
        userId: userId,
        organizationId: organizationId,
        permissionCode: ZxPermission.managePurchases.code,
      );
      if (!allowed) {
        return const FailureResult(
          PermissionFailure('You do not have permission to manage suppliers.'),
        );
      }
      final updated = await _database.transaction(() async {
        final existing = await (_database.select(_database.suppliers)
              ..where(
                (row) =>
                    row.id.equals(supplierId) &
                    row.organizationId.equals(organizationId),
              ))
            .getSingleOrNull();
        if (existing == null) return false;
        final now = DateTime.now();
        await (_database.update(_database.suppliers)
              ..where((row) => row.id.equals(supplierId)))
            .write(
          SuppliersCompanion(
            name: Value(normalized),
            contactName: Value(_nullableTrim(contactName)),
            phone: Value(_nullableTrim(phone)),
            email: Value(_nullableTrim(email)),
            address: Value(_nullableTrim(address)),
            updatedAt: Value(now),
            version: Value(existing.version + 1),
          ),
        );
        await AuditEventWriter(_database).record(
          organizationId: organizationId,
          branchId: null,
          actorUserId: userId,
          action: 'supplier.updated',
          entityType: 'supplier',
          entityId: supplierId,
          occurredAt: now,
        );
        return true;
      });
      if (!updated) {
        return const FailureResult(NotFoundFailure('Supplier not found.'));
      }
      return const Success(null);
    } catch (error, stack) {
      AppLogger.error(
        'Supplier update failed',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(DatabaseFailure('Could not update supplier.'));
    }
  }

  @override
  Future<Result<void>> setSupplierActive({
    required String organizationId,
    required String userId,
    required String supplierId,
    required bool isActive,
  }) async {
    try {
      final allowed = await _permissions.has(
        userId: userId,
        organizationId: organizationId,
        permissionCode: ZxPermission.managePurchases.code,
      );
      if (!allowed) {
        return const FailureResult(
          PermissionFailure('You do not have permission to manage suppliers.'),
        );
      }
      final updated = await _database.transaction(() async {
        final existing = await (_database.select(_database.suppliers)
              ..where(
                (row) =>
                    row.id.equals(supplierId) &
                    row.organizationId.equals(organizationId),
              ))
            .getSingleOrNull();
        if (existing == null) return false;
        if (existing.isActive == isActive) return true;
        final now = DateTime.now();
        await (_database.update(_database.suppliers)
              ..where((row) => row.id.equals(supplierId)))
            .write(
          SuppliersCompanion(
            isActive: Value(isActive),
            deletedAt: Value(isActive ? null : now),
            updatedAt: Value(now),
            version: Value(existing.version + 1),
          ),
        );
        await AuditEventWriter(_database).record(
          organizationId: organizationId,
          branchId: null,
          actorUserId: userId,
          action: isActive ? 'supplier.restored' : 'supplier.deactivated',
          entityType: 'supplier',
          entityId: supplierId,
          occurredAt: now,
        );
        return true;
      });
      if (!updated) {
        return const FailureResult(NotFoundFailure('Supplier not found.'));
      }
      return const Success(null);
    } catch (error, stack) {
      AppLogger.error(
        'Supplier status update failed',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(
        DatabaseFailure('Could not update supplier status.'),
      );
    }
  }

  @override
  Future<Result<void>> deleteSupplier({
    required String organizationId,
    required String userId,
    required String supplierId,
  }) =>
      _setSupplierDeleted(
        organizationId: organizationId,
        userId: userId,
        supplierId: supplierId,
        deleted: true,
      );

  @override
  Future<Result<void>> restoreSupplier({
    required String organizationId,
    required String userId,
    required String supplierId,
  }) =>
      _setSupplierDeleted(
        organizationId: organizationId,
        userId: userId,
        supplierId: supplierId,
        deleted: false,
      );

  Future<Result<void>> _setSupplierDeleted({
    required String organizationId,
    required String userId,
    required String supplierId,
    required bool deleted,
  }) async {
    try {
      final allowed = await _permissions.has(
        userId: userId,
        organizationId: organizationId,
        permissionCode: ZxPermission.managePurchases.code,
      );
      if (!allowed) {
        return const FailureResult(
          PermissionFailure('You do not have permission to manage suppliers.'),
        );
      }
      final deviceId = await DeviceIdentityService(_database).getOrCreate();
      final now = DateTime.now();
      final changed = await _database.transaction<bool>(() async {
        final existing = await (_database.select(_database.suppliers)
              ..where(
                (row) =>
                    row.id.equals(supplierId) &
                    row.organizationId.equals(organizationId),
              ))
            .getSingleOrNull();
        if (existing == null) return false;
        await (_database.update(_database.suppliers)
              ..where((row) => row.id.equals(supplierId)))
            .write(
          SuppliersCompanion(
            deletedAt: Value(deleted ? now : null),
            isActive: Value(deleted ? false : true),
            updatedAt: Value(now),
            version: Value(existing.version + 1),
          ),
        );
        await AuditEventWriter(_database).record(
          organizationId: organizationId,
          branchId: null,
          actorUserId: userId,
          action: deleted ? 'SUPPLIER_DELETED' : 'SUPPLIER_RESTORED',
          entityType: 'supplier',
          entityId: supplierId,
          occurredAt: now,
          details: {'deleted': deleted},
        );
        await SyncOutboxWriter(SyncOutboxRepositoryImpl(_database)).enqueue(
          organizationId: organizationId,
          entityType: 'supplier',
          entityId: supplierId,
          operation: deleted ? SyncOperation.delete : SyncOperation.upsert,
          payload: {
            'id': supplierId,
            'deleted': deleted,
            'updated_at': now.toIso8601String(),
          },
          baseVersion: existing.version,
          localVersion: existing.version + 1,
          deviceId: deviceId,
          userId: userId,
        );
        return true;
      });
      if (!changed) {
        return const FailureResult(NotFoundFailure('Supplier not found.'));
      }
      return const Success(null);
    } catch (error, stack) {
      AppLogger.error(
        'Supplier deletion state update failed',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(
        DatabaseFailure('Could not update supplier status.'),
      );
    }
  }

  @override
  Stream<List<PurchaseProduct>> watchPurchaseProducts({
    required String organizationId,
    String query = '',
  }) {
    final select = _database.select(_database.productVariants).join([
      innerJoin(
        _database.products,
        _database.products.id.equalsExp(_database.productVariants.productId),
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
    final normalized = query.trim().toLowerCase();
    return select.watch().map(
          (rows) => rows
              .map((result) {
                final variant = result.readTable(_database.productVariants);
                final product = result.readTable(_database.products);
                return PurchaseProduct(
                  variantId: variant.id,
                  productName: product.name,
                  variantName: variant.name,
                  sku: variant.sku,
                  unitCostMinor: variant.costPriceMinor,
                );
              })
              .where(
                (item) =>
                    normalized.isEmpty ||
                    item.displayName.toLowerCase().contains(normalized) ||
                    item.sku.toLowerCase().contains(normalized),
              )
              .toList(),
        );
  }

  @override
  Stream<List<PurchaseSummary>> watchPurchases({
    required String organizationId,
    String? branchId,
  }) {
    final select = _database.select(_database.purchases).join([
      innerJoin(
        _database.suppliers,
        _database.suppliers.id.equalsExp(_database.purchases.supplierId),
      ),
    ])
      ..where(_database.purchases.organizationId.equals(organizationId))
      ..orderBy([OrderingTerm.desc(_database.purchases.orderedAt)]);
    if (branchId != null) {
      select.where(_database.purchases.branchId.equals(branchId));
    }
    return select.watch().map(
          (rows) => rows.map((result) {
            final purchase = result.readTable(_database.purchases);
            return PurchaseSummary(
              id: purchase.id,
              purchaseNumber: purchase.purchaseNumber,
              supplierName: result.readTable(_database.suppliers).name,
              status: purchase.status,
              totalMinor: purchase.totalMinor,
              amountPaidMinor: purchase.amountPaidMinor,
              orderedAt: purchase.orderedAt,
              receivedAt: purchase.receivedAt,
            );
          }).toList(),
        );
  }

  @override
  Future<Result<String>> createPurchase({
    required String organizationId,
    required String userId,
    required String deviceId,
    required PurchaseDraft draft,
  }) async {
    if (draft.lines.isEmpty) {
      return const FailureResult(
        ValidationFailure('Add at least one product.'),
      );
    }
    if (draft.lines.map((line) => line.variantId).toSet().length !=
        draft.lines.length) {
      return const FailureResult(
        ValidationFailure('A product variant can appear only once.'),
      );
    }
    if (draft.idempotencyKey.trim().isEmpty) {
      return const FailureResult(
        ValidationFailure('Purchase operation identifier is missing.'),
      );
    }
    try {
      // Checked before the idempotency lookup so a retry cannot be used to
      // reach a purchase in a branch the caller is not assigned to.
      await _branchAccess.require(
        userId: userId,
        organizationId: organizationId,
        branchId: draft.branchId,
        action: 'create purchases for this branch',
      );
      final duplicate = await _purchaseByKey(draft.idempotencyKey);
      if (duplicate != null) return Success(duplicate.id);
      await _validateBranch(organizationId, draft.branchId);
      await _validateSupplier(organizationId, draft.supplierId);

      final lines = <_CheckedPurchaseLine>[];
      for (final line in draft.lines) {
        lines.add(await _loadLine(organizationId, line));
      }
      final total = PurchaseRules.total(draft.lines);
      final id = _uuid.v4();
      final now = DateTime.now();
      final number = _documentNumber('PO', now, id);
      await _database.transaction(() async {
        await _branchAccess.require(
          userId: userId,
          organizationId: organizationId,
          branchId: draft.branchId,
          action: 'create purchases for this branch',
        );
        final inTransaction = await _purchaseByKey(draft.idempotencyKey);
        if (inTransaction != null) return;
        await _database.into(_database.purchases).insert(
              PurchasesCompanion.insert(
                id: id,
                organizationId: organizationId,
                branchId: draft.branchId,
                supplierId: draft.supplierId,
                purchaseNumber: number,
                supplierInvoiceNumber:
                    Value(_nullableTrim(draft.supplierInvoiceNumber)),
                subtotalMinor: Value(total),
                totalMinor: Value(total),
                note: Value(_nullableTrim(draft.note)),
                idempotencyKey: draft.idempotencyKey,
                createdBy: userId,
                deviceId: Value(deviceId),
                orderedAt: Value(now),
                createdAt: Value(now),
                updatedAt: Value(now),
              ),
            );
        for (final line in lines) {
          await _database.into(_database.purchaseItems).insert(
                PurchaseItemsCompanion.insert(
                  id: _uuid.v4(),
                  purchaseId: id,
                  productVariantId: line.variant.id,
                  productName: line.product.name,
                  variantName: Value(line.variant.name),
                  sku: line.variant.sku,
                  quantityOrdered: line.quantity,
                  unitCostMinor: line.unitCostMinor,
                  lineTotalMinor: PurchaseRules.lineTotal(
                    unitCostMinor: line.unitCostMinor,
                    quantity: line.quantity,
                  ),
                ),
              );
        }
      });
      return Success(id);
    } on BranchAccessException catch (error) {
      return FailureResult(error.toFailure());
    } on _PurchaseRuleException catch (error) {
      return FailureResult(ValidationFailure(error.message));
    } on ArgumentError catch (error) {
      return FailureResult(ValidationFailure(error.message.toString()));
    } catch (error, stack) {
      AppLogger.error(
        'Purchase creation failed',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(DatabaseFailure('Could not create purchase.'));
    }
  }

  @override
  Future<Result<void>> receivePurchase({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String purchaseId,
  }) async {
    try {
      final purchase = await (_database.select(_database.purchases)
            ..where(
              (row) =>
                  row.id.equals(purchaseId) &
                  row.organizationId.equals(organizationId),
            ))
          .getSingleOrNull();
      if (purchase == null) {
        throw const _PurchaseRuleException('Purchase was not found.');
      }

      await _branchAccess.require(
        userId: userId,
        organizationId: organizationId,
        branchId: purchase.branchId,
        action: 'receive stock for this branch',
      );
      if (purchase.status == 'received') return const Success(null);
      if (purchase.status != 'draft') {
        throw const _PurchaseRuleException(
          'Only draft purchases can be received.',
        );
      }
      final items = await (_database.select(_database.purchaseItems)
            ..where((row) => row.purchaseId.equals(purchaseId)))
          .get();
      if (items.isEmpty) {
        throw const _PurchaseRuleException('Purchase has no items.');
      }
      final now = DateTime.now();
      await _database.transaction(() async {
        await _branchAccess.require(
          userId: userId,
          organizationId: organizationId,
          branchId: purchase.branchId,
          action: 'receive stock for this branch',
        );
        await _database.requireAccountingPeriodOpen(
          organizationId: organizationId,
          occurredAt: now,
        );
        for (var index = 0; index < items.length; index++) {
          final item = items[index];
          final remainingQuantity =
              item.quantityOrdered - item.quantityReceived;
          if (remainingQuantity <= 0) continue;
          await _updateVariantCostAfterReceipt(
            organizationId: organizationId,
            userId: userId,
            variantId: item.productVariantId,
            receivedQuantity: remainingQuantity,
            receivedUnitCostMinor: item.unitCostMinor,
            changedAt: now,
          );
          final level = await (_database.select(_database.inventoryLevels)
                ..where(
                  (row) =>
                      row.branchId.equals(purchase.branchId) &
                      row.productVariantId.equals(item.productVariantId),
                ))
              .getSingleOrNull();
          final current = level?.quantityOnHand ?? 0;
          final next = StockRules.quantityAfter(
            currentQuantity: current,
            quantityDelta: remainingQuantity,
          );
          if (level == null) {
            await _database.into(_database.inventoryLevels).insert(
                  InventoryLevelsCompanion.insert(
                    id: _uuid.v4(),
                    organizationId: organizationId,
                    branchId: purchase.branchId,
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
                  branchId: purchase.branchId,
                  productVariantId: item.productVariantId,
                  movementType: StockMovementType.purchaseReceived.code,
                  quantityDelta: remainingQuantity,
                  quantityAfter: next,
                  referenceType: const Value('purchase'),
                  referenceId: Value(purchaseId),
                  createdBy: Value(userId),
                  deviceId: Value(deviceId),
                  idempotencyKey:
                      Value('purchase:$purchaseId:item:$index:receive'),
                  createdAt: Value(now),
                ),
              );
          await _database.into(_database.purchaseReceiptEvents).insert(
                PurchaseReceiptEventsCompanion.insert(
                  id: _uuid.v4(),
                  organizationId: organizationId,
                  branchId: purchase.branchId,
                  purchaseId: purchase.id,
                  purchaseItemId: item.id,
                  quantity: remainingQuantity,
                  amountMinor: remainingQuantity * item.unitCostMinor,
                  idempotencyKey: 'purchase:$purchaseId:receipt:${item.id}',
                  occurredAt: now,
                ),
              );
          await (_database.update(_database.purchaseItems)
                ..where((row) => row.id.equals(item.id)))
              .write(
            PurchaseItemsCompanion(
              quantityReceived: Value(item.quantityOrdered),
            ),
          );
        }
        await (_database.update(_database.purchases)
              ..where((row) => row.id.equals(purchaseId)))
            .write(
          PurchasesCompanion(
            status: const Value('received'),
            receivedBy: Value(userId),
            receivedAt: Value(now),
            updatedAt: Value(now),
            version: Value(purchase.version + 1),
          ),
        );
      });
      return const Success(null);
    } on BranchAccessException catch (error) {
      return FailureResult(error.toFailure());
    } on _PurchaseRuleException catch (error) {
      return FailureResult(ValidationFailure(error.message));
    } on StateError catch (error) {
      return FailureResult(ValidationFailure(error.message));
    } catch (error, stack) {
      AppLogger.error(
        'Purchase receiving failed',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(
        DatabaseFailure('Could not receive purchase. No stock was changed.'),
      );
    }
  }

  @override
  Future<Result<void>> receivePurchaseItems({
    required String organizationId,
    required String userId,
    required String deviceId,
    required PurchaseReceiveDraft draft,
  }) async {
    if (draft.idempotencyKey.trim().isEmpty) {
      return const FailureResult(
        ValidationFailure('Receive operation identifier is missing.'),
      );
    }
    if (draft.lines.isEmpty) {
      return const FailureResult(
        ValidationFailure('Select at least one quantity to receive.'),
      );
    }
    if (draft.lines.map((line) => line.variantId).toSet().length !=
        draft.lines.length) {
      return const FailureResult(
        ValidationFailure('A product can appear only once.'),
      );
    }
    for (final line in draft.lines) {
      if (line.quantity <= 0) {
        return const FailureResult(
          ValidationFailure('Received quantities must be greater than zero.'),
        );
      }
    }
    try {
      final now = DateTime.now();
      await _database.transaction(() async {
        final purchase = await (_database.select(_database.purchases)
              ..where(
                (row) =>
                    row.id.equals(draft.purchaseId) &
                    row.organizationId.equals(organizationId),
              ))
            .getSingleOrNull();
        if (purchase == null) {
          throw const _PurchaseRuleException('Purchase was not found.');
        }
        await _branchAccess.require(
          userId: userId,
          organizationId: organizationId,
          branchId: purchase.branchId,
          action: 'receive stock for this branch',
        );
        final keys = [
          for (final line in draft.lines)
            'purchase:${purchase.id}:receive:${draft.idempotencyKey}:${line.variantId}',
        ];
        final existingEvents = await (_database.select(
          _database.purchaseReceiptEvents,
        )..where(
                (row) => row.idempotencyKey.isIn(keys),
              ))
            .get();
        if (existingEvents.length == keys.length) return;
        if (existingEvents.isNotEmpty) {
          throw StateError(
            'This receive operation is partially recorded.',
          );
        }
        if (purchase.status == 'received') {
          throw const _PurchaseRuleException(
            'This purchase is already fully received.',
          );
        }
        if (purchase.status != 'draft') {
          throw const _PurchaseRuleException(
            'Only draft purchases can receive stock.',
          );
        }
        await _database.requireAccountingPeriodOpen(
          organizationId: organizationId,
          occurredAt: now,
        );
        final items = await (_database.select(_database.purchaseItems)
              ..where((row) => row.purchaseId.equals(purchase.id)))
            .get();
        var allReceived = true;
        for (final line in draft.lines) {
          final matches = items.where(
            (candidate) => candidate.productVariantId == line.variantId,
          );
          if (matches.isEmpty) {
            throw const _PurchaseRuleException(
              'A selected purchase item was not found.',
            );
          }
          final item = matches.single;
          final remaining = item.quantityOrdered - item.quantityReceived;
          if (line.quantity > remaining) {
            throw _PurchaseRuleException(
              'Cannot receive more than $remaining units of ${item.sku}.',
            );
          }
          await _updateVariantCostAfterReceipt(
            organizationId: organizationId,
            userId: userId,
            variantId: line.variantId,
            receivedQuantity: line.quantity,
            receivedUnitCostMinor: item.unitCostMinor,
            changedAt: now,
          );
          final level = await (_database.select(_database.inventoryLevels)
                ..where(
                  (row) =>
                      row.branchId.equals(purchase.branchId) &
                      row.productVariantId.equals(line.variantId),
                ))
              .getSingleOrNull();
          final current = level?.quantityOnHand ?? 0;
          final next = StockRules.quantityAfter(
            currentQuantity: current,
            quantityDelta: line.quantity,
          );
          if (level == null) {
            await _database.into(_database.inventoryLevels).insert(
                  InventoryLevelsCompanion.insert(
                    id: _uuid.v4(),
                    organizationId: organizationId,
                    branchId: purchase.branchId,
                    productVariantId: line.variantId,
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
          await (_database.update(_database.purchaseItems)
                ..where((row) => row.id.equals(item.id)))
              .write(
            PurchaseItemsCompanion(
              quantityReceived: Value(item.quantityReceived + line.quantity),
            ),
          );
          await _database.into(_database.stockMovements).insert(
                StockMovementsCompanion.insert(
                  id: _uuid.v4(),
                  organizationId: organizationId,
                  branchId: purchase.branchId,
                  productVariantId: line.variantId,
                  movementType: StockMovementType.purchaseReceived.code,
                  quantityDelta: line.quantity,
                  quantityAfter: next,
                  referenceType: const Value('purchase'),
                  referenceId: Value(purchase.id),
                  createdBy: Value(userId),
                  deviceId: Value(deviceId),
                  idempotencyKey: Value(
                    'purchase:${purchase.id}:receive:${draft.idempotencyKey}:${line.variantId}',
                  ),
                  createdAt: Value(now),
                ),
              );
          await _database.into(_database.purchaseReceiptEvents).insert(
                PurchaseReceiptEventsCompanion.insert(
                  id: _uuid.v4(),
                  organizationId: organizationId,
                  branchId: purchase.branchId,
                  purchaseId: purchase.id,
                  purchaseItemId: item.id,
                  quantity: line.quantity,
                  amountMinor: line.quantity * item.unitCostMinor,
                  idempotencyKey:
                      'purchase:${purchase.id}:receive:${draft.idempotencyKey}:${line.variantId}',
                  occurredAt: now,
                ),
              );
        }
        for (final item in items) {
          final receivedLine = draft.lines.where(
            (line) => line.variantId == item.productVariantId,
          );
          final received = receivedLine.isEmpty
              ? item.quantityReceived
              : item.quantityReceived + receivedLine.single.quantity;
          if (received < item.quantityOrdered) allReceived = false;
        }
        if (allReceived) {
          await (_database.update(_database.purchases)
                ..where((row) => row.id.equals(purchase.id)))
              .write(
            PurchasesCompanion(
              status: const Value('received'),
              receivedBy: Value(userId),
              receivedAt: Value(now),
              updatedAt: Value(now),
              version: Value(purchase.version + 1),
            ),
          );
        }
      });
      return const Success(null);
    } on BranchAccessException catch (error) {
      return FailureResult(error.toFailure());
    } on _PurchaseRuleException catch (error) {
      return FailureResult(ValidationFailure(error.message));
    } on StateError catch (error) {
      return FailureResult(ValidationFailure(error.message));
    } catch (error, stack) {
      AppLogger.error(
        'Partial purchase receiving failed',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(
        DatabaseFailure('Could not receive selected items.'),
      );
    }
  }

  @override
  Future<Result<void>> closePurchaseShort({
    required String organizationId,
    required String userId,
    required String deviceId,
    required PurchaseCloseDraft draft,
  }) async {
    final reason = draft.reason.trim();
    if (reason.isEmpty) {
      return const FailureResult(
        ValidationFailure('A close reason is required.'),
      );
    }
    if (draft.idempotencyKey.trim().isEmpty) {
      return const FailureResult(
        ValidationFailure('Close operation identifier is missing.'),
      );
    }
    try {
      final purchase = await (_database.select(_database.purchases)
            ..where(
              (row) =>
                  row.id.equals(draft.purchaseId) &
                  row.organizationId.equals(organizationId),
            ))
          .getSingleOrNull();
      if (purchase == null) {
        throw const _PurchaseRuleException('Purchase was not found.');
      }

      await _branchAccess.require(
        userId: userId,
        organizationId: organizationId,
        branchId: purchase.branchId,
        action: 'close purchases for this branch',
      );

      if (purchase.status == 'closed_short') {
        final marker = '[Short-close idempotency:${draft.idempotencyKey}]';
        final note = purchase.note ?? '';
        if (note.contains(marker) ||
            !note.contains('[Short-close idempotency:')) {
          return const Success(null);
        }
        throw const _PurchaseRuleException(
          'This purchase is already closed short.',
        );
      }
      if (purchase.status != 'draft') {
        throw const _PurchaseRuleException(
          'Only draft purchases can be closed short.',
        );
      }

      final items = await (_database.select(_database.purchaseItems)
            ..where((row) => row.purchaseId.equals(draft.purchaseId)))
          .get();
      if (items.isEmpty) {
        throw const _PurchaseRuleException('Purchase has no items.');
      }

      var receivedQuantity = 0;
      var orderedQuantity = 0;
      var finalTotalMinor = 0;
      for (final item in items) {
        receivedQuantity += item.quantityReceived;
        orderedQuantity += item.quantityOrdered;
        finalTotalMinor += item.quantityReceived * item.unitCostMinor;
      }
      PurchaseRules.validateShortClose(
        reason: reason,
        quantityReceived: receivedQuantity,
        quantityOrdered: orderedQuantity,
      );

      final now = DateTime.now();
      await _database.transaction(() async {
        await _branchAccess.require(
          userId: userId,
          organizationId: organizationId,
          branchId: purchase.branchId,
          action: 'close purchases for this branch',
        );
        await _database.requireAccountingPeriodOpen(
          organizationId: organizationId,
          occurredAt: now,
        );

        final current = await (_database.select(_database.purchases)
              ..where((row) => row.id.equals(purchase.id)))
            .getSingle();
        if (current.status == 'closed_short') {
          return;
        }
        if (current.status != 'draft') {
          throw const _PurchaseRuleException(
            'Only draft purchases can be closed short.',
          );
        }
        if (current.amountPaidMinor > finalTotalMinor) {
          throw const _PurchaseRuleException(
            'Payments exceed the final payable amount for this short close.',
          );
        }

        for (final item in items) {
          await (_database.update(_database.purchaseItems)
                ..where((row) => row.id.equals(item.id)))
              .write(
            PurchaseItemsCompanion(
              lineTotalMinor: Value(item.quantityReceived * item.unitCostMinor),
            ),
          );
        }

        final originalNote = current.note?.trim();
        final closeMarker = '[Short-close idempotency:${draft.idempotencyKey}]';
        final updatedNote = originalNote == null || originalNote.isEmpty
            ? '$closeMarker\nShort-close reason: $reason'
            : '$originalNote\n$closeMarker\nShort-close reason: $reason';

        await (_database.update(_database.purchases)
              ..where((row) => row.id.equals(purchase.id)))
            .write(
          PurchasesCompanion(
            status: const Value('closed_short'),
            subtotalMinor: Value(finalTotalMinor),
            totalMinor: Value(finalTotalMinor),
            note: Value(updatedNote),
            receivedBy: Value(userId),
            receivedAt: Value(purchase.receivedAt ?? now),
            deviceId: Value(deviceId),
            updatedAt: Value(now),
            version: Value(purchase.version + 1),
          ),
        );
        await AuditEventWriter(_database).record(
          organizationId: organizationId,
          branchId: purchase.branchId,
          actorUserId: userId,
          action: 'purchase.closed_short',
          entityType: 'purchase',
          entityId: purchase.id,
          referenceType: 'purchase',
          referenceId: purchase.id,
          occurredAt: now,
          details: {
            'received_quantity': receivedQuantity,
            'ordered_quantity': orderedQuantity,
            'payable_minor': finalTotalMinor,
          },
        );
      });
      return const Success(null);
    } on BranchAccessException catch (error) {
      return FailureResult(error.toFailure());
    } on _PurchaseRuleException catch (error) {
      return FailureResult(ValidationFailure(error.message));
    } on ArgumentError catch (error) {
      return FailureResult(ValidationFailure(error.message.toString()));
    } on StateError catch (error) {
      return FailureResult(ValidationFailure(error.message));
    } catch (error, stack) {
      AppLogger.error(
        'Short purchase close failed',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(
        DatabaseFailure('Could not close purchase short.'),
      );
    }
  }

  @override
  Future<Result<String>> addPayment({
    required String organizationId,
    required String userId,
    required PurchasePaymentDraft draft,
  }) async {
    if (draft.idempotencyKey.trim().isEmpty) {
      return const FailureResult(
        ValidationFailure('Payment operation identifier is missing.'),
      );
    }
    try {
      final id = _uuid.v4();
      final now = DateTime.now();
      final paymentId = await _database.transaction<String>(() async {
        final purchase = await (_database.select(_database.purchases)
              ..where(
                (row) =>
                    row.id.equals(draft.purchaseId) &
                    row.organizationId.equals(organizationId),
              ))
            .getSingleOrNull();
        if (purchase == null) {
          throw const _PurchaseRuleException('Purchase was not found.');
        }
        await _branchAccess.require(
          userId: userId,
          organizationId: organizationId,
          branchId: purchase.branchId,
          action: 'record payments for this branch',
        );
        final existing = await (_database.select(_database.purchasePayments)
              ..where(
                (row) => row.idempotencyKey.equals(draft.idempotencyKey),
              ))
            .getSingleOrNull();
        if (existing != null) return existing.id;
        await _database.requireAccountingPeriodOpen(
          organizationId: organizationId,
          occurredAt: now,
        );
        PurchaseRules.validatePayment(
          totalMinor: purchase.totalMinor,
          alreadyPaidMinor: purchase.amountPaidMinor,
          paymentMinor: draft.amountMinor,
        );
        await _database.into(_database.purchasePayments).insert(
              PurchasePaymentsCompanion.insert(
                id: id,
                purchaseId: purchase.id,
                paymentMethod: Value(draft.paymentMethod),
                amountMinor: draft.amountMinor,
                reference: Value(_nullableTrim(draft.reference)),
                idempotencyKey: Value(draft.idempotencyKey),
                createdBy: userId,
                paidAt: Value(now),
              ),
            );
        await _database.into(_database.financialTransactions).insert(
              FinancialTransactionsCompanion.insert(
                id: _uuid.v4(),
                organizationId: organizationId,
                branchId: Value(purchase.branchId),
                transactionType: 'purchase_payment',
                referenceType: const Value('purchase'),
                referenceId: Value(purchase.id),
                amountMinor: -draft.amountMinor,
                paymentMethod: Value(draft.paymentMethod),
                idempotencyKey: 'purchase_payment:$id',
                createdBy: Value(userId),
                occurredAt: now,
              ),
            );
        await (_database.update(_database.purchases)
              ..where((row) => row.id.equals(purchase.id)))
            .write(
          PurchasesCompanion(
            amountPaidMinor:
                Value(purchase.amountPaidMinor + draft.amountMinor),
            updatedAt: Value(now),
            version: Value(purchase.version + 1),
          ),
        );
        return id;
      });
      return Success(paymentId);
    } on BranchAccessException catch (error) {
      return FailureResult(error.toFailure());
    } on _PurchaseRuleException catch (error) {
      return FailureResult(ValidationFailure(error.message));
    } on ArgumentError catch (error) {
      return FailureResult(ValidationFailure(error.message.toString()));
    } on StateError catch (error) {
      return FailureResult(ValidationFailure(error.message));
    } catch (error, stack) {
      AppLogger.error(
        'Purchase payment failed',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(DatabaseFailure('Could not record payment.'));
    }
  }

  @override
  Future<Result<String>> returnToSupplier({
    required String organizationId,
    required String userId,
    required String deviceId,
    required SupplierReturnDraft draft,
  }) async {
    if (draft.lines.isEmpty || draft.reason.trim().isEmpty) {
      return const FailureResult(
        ValidationFailure('Return items and a reason are required.'),
      );
    }
    for (final line in draft.lines) {
      if (line.quantity <= 0) {
        return const FailureResult(
          ValidationFailure('Return quantities must be greater than zero.'),
        );
      }
    }
    if (draft.reimbursementMinor < 0) {
      return const FailureResult(
        ValidationFailure('Reimbursement amount cannot be negative.'),
      );
    }
    if (draft.settlementType == SupplierReturnSettlement.none &&
        draft.reimbursementMinor > 0) {
      return const FailureResult(
        ValidationFailure('Select a reimbursement or credit settlement.'),
      );
    }
    if (draft.settlementType != SupplierReturnSettlement.none &&
        draft.reimbursementMinor <= 0) {
      return const FailureResult(
        ValidationFailure('Enter a reimbursement or credit amount.'),
      );
    }
    try {
      // Checked before the idempotency lookup so a retry cannot be used to
      // reach a return in a branch the caller is not assigned to.
      await _branchAccess.require(
        userId: userId,
        organizationId: organizationId,
        branchId: draft.branchId,
        action: 'return stock from this branch',
      );
      final existing = await (_database.select(_database.supplierReturns)
            ..where((row) => row.idempotencyKey.equals(draft.idempotencyKey)))
          .getSingleOrNull();
      if (existing != null) return Success(existing.id);
      await _validateBranch(organizationId, draft.branchId);
      await _validateSupplier(organizationId, draft.supplierId);
      final total = draft.lines.fold(
        0,
        (sum, line) =>
            sum +
            PurchaseRules.lineTotal(
              unitCostMinor: line.unitCostMinor,
              quantity: line.quantity,
            ),
      );
      if (draft.reimbursementMinor > total) {
        return const FailureResult(
          ValidationFailure(
            'Reimbursement amount cannot exceed the return value.',
          ),
        );
      }
      final id = _uuid.v4();
      final now = DateTime.now();
      await _database.transaction(() async {
        await _branchAccess.require(
          userId: userId,
          organizationId: organizationId,
          branchId: draft.branchId,
          action: 'return stock from this branch',
        );
        await _database.requireAccountingPeriodOpen(
          organizationId: organizationId,
          occurredAt: now,
        );
        await _database.into(_database.supplierReturns).insert(
              SupplierReturnsCompanion.insert(
                id: id,
                organizationId: organizationId,
                branchId: draft.branchId,
                supplierId: draft.supplierId,
                purchaseId: Value(draft.purchaseId),
                returnNumber: _documentNumber('SR', now, id),
                totalMinor: total,
                reimbursementMinor: Value(draft.reimbursementMinor),
                settlementType: Value(draft.settlementType.code),
                reason: draft.reason.trim(),
                note: Value(_nullableTrim(draft.note)),
                idempotencyKey: draft.idempotencyKey,
                createdBy: userId,
                deviceId: Value(deviceId),
                completedAt: Value(now),
                createdAt: Value(now),
              ),
            );
        if (draft.reimbursementMinor > 0) {
          final isCredit =
              draft.settlementType == SupplierReturnSettlement.credit;
          await _database.into(_database.financialTransactions).insert(
                FinancialTransactionsCompanion.insert(
                  id: _uuid.v4(),
                  organizationId: organizationId,
                  branchId: Value(draft.branchId),
                  transactionType: isCredit
                      ? 'supplier_return_credit'
                      : 'supplier_return_reimbursement',
                  referenceType: const Value('supplier_return'),
                  referenceId: Value(id),
                  amountMinor: draft.reimbursementMinor,
                  paymentMethod: Value(
                    isCredit ? 'supplier_credit' : 'cash',
                  ),
                  note: Value(
                    isCredit
                        ? 'Supplier credit for returned stock'
                        : 'Supplier reimbursement for returned stock',
                  ),
                  idempotencyKey:
                      'supplier_return:$id:${isCredit ? 'credit' : 'reimbursement'}',
                  createdBy: Value(userId),
                  occurredAt: now,
                ),
              );
        }
        for (var index = 0; index < draft.lines.length; index++) {
          final line = draft.lines[index];
          final variant = await (_database.select(_database.productVariants)
                ..where(
                  (row) =>
                      row.id.equals(line.variantId) &
                      row.organizationId.equals(organizationId),
                ))
              .getSingleOrNull();
          if (variant == null) {
            throw const _PurchaseRuleException('Return product was not found.');
          }
          final level = await (_database.select(_database.inventoryLevels)
                ..where(
                  (row) =>
                      row.branchId.equals(draft.branchId) &
                      row.productVariantId.equals(line.variantId),
                ))
              .getSingleOrNull();
          final current = level?.quantityOnHand ?? 0;
          // Previously a missing inventory row crashed on a null check and
          // surfaced as a generic database error. Report it as a rule failure.
          if (level == null || current < line.quantity) {
            throw _PurchaseRuleException(
              'Insufficient stock to return ${variant.sku}. '
              'Available: $current.',
            );
          }
          final next = StockRules.quantityAfter(
            currentQuantity: current,
            quantityDelta: -line.quantity,
          );
          await (_database.update(_database.inventoryLevels)
                ..where((row) => row.id.equals(level.id)))
              .write(
            InventoryLevelsCompanion(
              quantityOnHand: Value(next),
              updatedAt: Value(now),
              version: Value(level.version + 1),
            ),
          );
          await _database.into(_database.supplierReturnItems).insert(
                SupplierReturnItemsCompanion.insert(
                  id: _uuid.v4(),
                  supplierReturnId: id,
                  productVariantId: line.variantId,
                  quantity: line.quantity,
                  unitCostMinor: variant.costPriceMinor,
                  lineTotalMinor: variant.costPriceMinor * line.quantity,
                ),
              );
          await _database.into(_database.stockMovements).insert(
                StockMovementsCompanion.insert(
                  id: _uuid.v4(),
                  organizationId: organizationId,
                  branchId: draft.branchId,
                  productVariantId: line.variantId,
                  movementType: StockMovementType.supplierReturn.code,
                  quantityDelta: -line.quantity,
                  quantityAfter: next,
                  referenceType: const Value('supplier_return'),
                  referenceId: Value(id),
                  createdBy: Value(userId),
                  deviceId: Value(deviceId),
                  idempotencyKey: Value('supplier-return:$id:item:$index'),
                  createdAt: Value(now),
                ),
              );
        }
      });
      return Success(id);
    } on BranchAccessException catch (error) {
      return FailureResult(error.toFailure());
    } on _PurchaseRuleException catch (error) {
      return FailureResult(ValidationFailure(error.message));
    } on ArgumentError catch (error) {
      return FailureResult(ValidationFailure(error.message.toString()));
    } on StateError catch (error) {
      return FailureResult(ValidationFailure(error.message));
    } catch (error, stack) {
      AppLogger.error(
        'Supplier return failed',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(
        DatabaseFailure('Could not complete supplier return.'),
      );
    }
  }

  @override
  Future<PurchaseDetail?> purchaseDetail({
    required String organizationId,
    required String purchaseId,
  }) async {
    final query = _database.select(_database.purchases).join([
      innerJoin(
        _database.suppliers,
        _database.suppliers.id.equalsExp(_database.purchases.supplierId),
      ),
    ])
      ..where(
        _database.purchases.id.equals(purchaseId) &
            _database.purchases.organizationId.equals(organizationId),
      );
    final result = await query.getSingleOrNull();
    if (result == null) return null;
    final purchase = result.readTable(_database.purchases);
    final items = await (_database.select(_database.purchaseItems)
          ..where((row) => row.purchaseId.equals(purchaseId)))
        .get();
    final lines = <PurchaseDetailLine>[];
    for (final item in items) {
      final returnedRows =
          await (_database.select(_database.supplierReturnItems).join([
        innerJoin(
          _database.supplierReturns,
          _database.supplierReturns.id
              .equalsExp(_database.supplierReturnItems.supplierReturnId),
        ),
      ])
                ..where(
                  _database.supplierReturns.purchaseId.equals(purchaseId) &
                      _database.supplierReturnItems.productVariantId
                          .equals(item.productVariantId),
                ))
              .get();
      final returned = returnedRows.fold<int>(
        0,
        (sum, row) =>
            sum + row.readTable(_database.supplierReturnItems).quantity,
      );
      lines.add(
        PurchaseDetailLine(
          variantId: item.productVariantId,
          displayName:
              item.variantName == null || item.variantName!.trim().isEmpty
                  ? item.productName
                  : '${item.productName} · ${item.variantName}',
          sku: item.sku,
          quantityOrdered: item.quantityOrdered,
          quantityReceived: item.quantityReceived,
          quantityReturned: returned,
          unitCostMinor: item.unitCostMinor,
          lineTotalOverrideMinor: item.lineTotalMinor,
        ),
      );
    }
    String? closeReason;
    if (purchase.status == 'closed_short') {
      const marker = 'Short-close reason: ';
      final index = purchase.note?.indexOf(marker) ?? -1;
      if (index >= 0) {
        closeReason = purchase.note!.substring(index + marker.length).trim();
      }
    }
    return PurchaseDetail(
      id: purchase.id,
      purchaseNumber: purchase.purchaseNumber,
      branchId: purchase.branchId,
      supplierId: purchase.supplierId,
      supplierName: result.readTable(_database.suppliers).name,
      status: purchase.status,
      lines: lines,
      closeReason: closeReason,
    );
  }

  Future<PurchaseRow?> _purchaseByKey(String key) =>
      (_database.select(_database.purchases)
            ..where((row) => row.idempotencyKey.equals(key)))
          .getSingleOrNull();

  Future<void> _updateVariantCostAfterReceipt({
    required String organizationId,
    required String userId,
    required String variantId,
    required int receivedQuantity,
    required int receivedUnitCostMinor,
    required DateTime changedAt,
  }) async {
    final variant = await (_database.select(_database.productVariants)
          ..where(
            (row) =>
                row.id.equals(variantId) &
                row.organizationId.equals(organizationId),
          ))
        .getSingleOrNull();
    if (variant == null) {
      throw const _PurchaseRuleException('A received product was not found.');
    }

    // Variant cost is shared across branches, so include all organization stock.
    final stockLevels = await (_database.select(_database.inventoryLevels)
          ..where(
            (row) =>
                row.organizationId.equals(organizationId) &
                row.productVariantId.equals(variantId),
          ))
        .get();
    final currentQuantity = stockLevels.fold<int>(
      0,
      (quantity, level) => quantity + level.quantityOnHand,
    );
    final totalQuantity = currentQuantity + receivedQuantity;
    final nextCostMinor = currentQuantity <= 0
        ? receivedUnitCostMinor
        : (variant.costPriceMinor * currentQuantity +
                receivedUnitCostMinor * receivedQuantity +
                totalQuantity ~/ 2) ~/
            totalQuantity;
    if (nextCostMinor == variant.costPriceMinor) return;

    await (_database.update(_database.productVariants)
          ..where((row) => row.id.equals(variantId)))
        .write(
      ProductVariantsCompanion(
        costPriceMinor: Value(nextCostMinor),
        updatedAt: Value(changedAt),
        version: Value(variant.version + 1),
      ),
    );
    await _database.into(_database.productPriceChanges).insert(
          ProductPriceChangesCompanion.insert(
            id: _uuid.v4(),
            organizationId: organizationId,
            productVariantId: variantId,
            oldCostMinor: variant.costPriceMinor,
            newCostMinor: nextCostMinor,
            oldSellingPriceMinor: variant.sellingPriceMinor,
            newSellingPriceMinor: variant.sellingPriceMinor,
            oldWholesalePriceMinor: Value(variant.wholesalePriceMinor),
            newWholesalePriceMinor: Value(variant.wholesalePriceMinor),
            reason: 'Purchase received (weighted-average cost)',
            changedBy: userId,
            changedAt: Value(changedAt),
          ),
        );
  }

  Future<_CheckedPurchaseLine> _loadLine(
    String organizationId,
    PurchaseLineDraft draft,
  ) async {
    PurchaseRules.lineTotal(
      unitCostMinor: draft.unitCostMinor,
      quantity: draft.quantity,
    );
    final query = _database.select(_database.productVariants).join([
      innerJoin(
        _database.products,
        _database.products.id.equalsExp(_database.productVariants.productId),
      ),
    ])
      ..where(
        _database.productVariants.id.equals(draft.variantId) &
            _database.productVariants.organizationId.equals(organizationId) &
            _database.productVariants.deletedAt.isNull() &
            _database.products.deletedAt.isNull(),
      );
    final result = await query.getSingleOrNull();
    if (result == null) {
      throw const _PurchaseRuleException('A selected product was not found.');
    }
    return _CheckedPurchaseLine(
      variant: result.readTable(_database.productVariants),
      product: result.readTable(_database.products),
      quantity: draft.quantity,
      unitCostMinor: draft.unitCostMinor,
    );
  }

  Future<void> _validateBranch(String organizationId, String branchId) async {
    final row = await (_database.select(_database.branches)
          ..where(
            (row) =>
                row.id.equals(branchId) &
                row.organizationId.equals(organizationId) &
                row.isActive.equals(true) &
                row.deletedAt.isNull(),
          ))
        .getSingleOrNull();
    if (row == null) {
      throw const _PurchaseRuleException('Branch is not available.');
    }
  }

  Future<void> _validateSupplier(
    String organizationId,
    String supplierId,
  ) async {
    final row = await (_database.select(_database.suppliers)
          ..where(
            (row) =>
                row.id.equals(supplierId) &
                row.organizationId.equals(organizationId) &
                row.isActive.equals(true) &
                row.deletedAt.isNull(),
          ))
        .getSingleOrNull();
    if (row == null) {
      throw const _PurchaseRuleException('Supplier is not available.');
    }
  }

  String _documentNumber(String prefix, DateTime now, String id) =>
      '$prefix-${now.year}${now.month.toString().padLeft(2, '0')}'
      '${now.day.toString().padLeft(2, '0')}-${id.substring(0, 6).toUpperCase()}';

  String? _nullableTrim(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }
}

class _CheckedPurchaseLine {
  const _CheckedPurchaseLine({
    required this.variant,
    required this.product,
    required this.quantity,
    required this.unitCostMinor,
  });

  final ProductVariantRow variant;
  final ProductRow product;
  final int quantity;
  final int unitCostMinor;
}

class _PurchaseRuleException implements Exception {
  const _PurchaseRuleException(this.message);
  final String message;
}
