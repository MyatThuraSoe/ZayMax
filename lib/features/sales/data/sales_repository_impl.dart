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
import '../../inventory/domain/entities/inventory_entities.dart';
import '../../inventory/domain/services/stock_rules.dart';
import '../../pricing/domain/services/price_resolver.dart';
import '../../promotions/domain/entities/promotion_entities.dart';
import '../../promotions/domain/services/promotion_rules.dart';
import '../../settings/data/organization_settings_repository_impl.dart';
import '../../shifts/domain/services/shift_attribution.dart';
import '../domain/entities/sales_entities.dart';
import '../domain/repositories/sales_repository.dart';
import '../domain/services/sale_rules.dart';

class SalesRepositoryImpl implements SalesRepository {
  SalesRepositoryImpl(this._database);

  final AppDatabase _database;
  final Uuid _uuid = const Uuid();

  BranchAccess get _branchAccess => BranchAccess(_database);
  SyncOutboxWriter get _syncOutbox =>
      SyncOutboxWriter(SyncOutboxRepositoryImpl(_database));

  @override
  Stream<List<PosProduct>> watchPosProducts({
    required String organizationId,
    required String branchId,
    String query = '',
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
            _database.productVariants.sku.contains(normalized) |
            _database.barcodes.code.contains(normalized),
      );
    }
    return select.watch().map((rows) {
      final products = <PosProduct>[];
      for (final result in rows) {
        final variant = result.readTable(_database.productVariants);
        final product = result.readTable(_database.products);
        final barcode = result.readTableOrNull(_database.barcodes)?.code;
        final level = result.readTableOrNull(_database.inventoryLevels);
        products.add(
          PosProduct(
            variantId: variant.id,
            productId: product.id,
            categoryId: product.categoryId,
            productName: product.name,
            variantName: variant.name,
            sku: variant.sku,
            barcode: barcode,
            unitSymbol: result.readTable(_database.units).symbol,
            quantityOnHand: level?.quantityOnHand ?? 0,
            unitPriceMinor: variant.sellingPriceMinor,
            baseUnitPriceMinor: variant.sellingPriceMinor,
          ),
        );
      }
      return products;
    });
  }

  @override
  Stream<List<CustomerSummary>> watchCustomers({
    required String organizationId,
    String query = '',
  }) {
    final normalized = query.trim().toLowerCase();
    return _database
        .customSelect(
          'SELECT c.id, c.name, c.phone, c.credit_limit_minor, '
          '(SELECT COALESCE(SUM(t.amount_minor), 0) FROM customer_transactions t '
          ' WHERE t.organization_id = c.organization_id AND t.customer_id = c.id) '
          'AS balance_minor FROM customers c '
          'WHERE c.organization_id = ? AND c.is_active = 1 AND c.deleted_at IS NULL '
          'ORDER BY c.name COLLATE NOCASE',
          variables: [Variable.withString(organizationId)],
          readsFrom: {_database.customers, _database.customerTransactions},
        )
        .watch()
        .map(
          (rows) => [
            for (final row in rows)
              if (normalized.isEmpty ||
                  row.read<String>('name').toLowerCase().contains(normalized) ||
                  (row.read<String?>('phone') ?? '')
                      .toLowerCase()
                      .contains(normalized))
                CustomerSummary(
                  id: row.read<String>('id'),
                  name: row.read<String>('name'),
                  phone: row.read<String?>('phone'),
                  balanceMinor: row.read<int>('balance_minor'),
                  creditLimitMinor: row.read<int>('credit_limit_minor'),
                ),
          ],
        );
  }

  @override
  Future<Result<String>> createCustomer({
    required String organizationId,
    required String name,
    String? phone,
  }) async {
    final normalizedName = name.trim();
    if (normalizedName.isEmpty) {
      return const FailureResult(
        ValidationFailure('Customer name is required.'),
      );
    }
    try {
      final id = _uuid.v4();
      await _database.into(_database.customers).insert(
            CustomersCompanion.insert(
              id: id,
              organizationId: organizationId,
              name: normalizedName,
              phone: Value(_nullableTrim(phone)),
            ),
          );
      return Success(id);
    } catch (error, stack) {
      AppLogger.error(
        'Customer creation failed',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(
        DatabaseFailure('Could not create the customer.'),
      );
    }
  }

  @override
  Future<Result<CompletedSale>> completeCashSale({
    required String organizationId,
    required String userId,
    required String deviceId,
    required SaleDraft draft,
  }) async {
    if (draft.lines.isEmpty) {
      return const FailureResult(
        ValidationFailure('Add at least one product to the cart.'),
      );
    }
    final uniqueVariants = draft.lines.map((line) => line.variantId).toSet();
    if (uniqueVariants.length != draft.lines.length) {
      return const FailureResult(
        ValidationFailure('A product variant can appear only once in a sale.'),
      );
    }
    if (draft.idempotencyKey.trim().isEmpty) {
      return const FailureResult(
        ValidationFailure('Checkout operation identifier is missing.'),
      );
    }

    try {
      // Checked before the idempotency lookup so a retry cannot be used to
      // read a sale from a branch the caller is not assigned to.
      await _branchAccess.require(
        userId: userId,
        organizationId: organizationId,
        branchId: draft.branchId,
        action: 'sell in this branch',
      );
      final existing = await _saleByIdempotencyKey(draft.idempotencyKey);
      if (existing != null) return Success(_mapCompleted(existing));
      await _validateBranch(organizationId, draft.branchId);
      if (draft.customerId != null) {
        await _validateCustomer(organizationId, draft.customerId!);
      }

      final organization = await (_database.select(_database.organizations)
            ..where((row) => row.id.equals(organizationId)))
          .getSingle();
      final now = DateTime.now();
      final priceListPrices = draft.priceListId == null
          ? const <String, int>{}
          : await _priceListPrices(organizationId, draft.priceListId!);
      final promotions = await _activePromotions(organizationId);
      final lineData = <_CheckedSaleLine>[];
      for (final line in draft.lines) {
        final checked = await _loadSaleLine(
          organizationId,
          line,
          now: now,
          priceListPrices: priceListPrices,
          promotions: promotions,
        );
        lineData.add(checked);
      }
      final normalizedLines = [
        for (final line in lineData)
          SaleLineDraft(
            variantId: line.variant.id,
            quantity: line.quantity,
            unitPriceMinor: line.unitPriceMinor,
          ),
      ];
      final subtotal = SaleRules.subtotal(normalizedLines);
      final promoTotal = lineData.fold<int>(
        0,
        (sum, line) => sum + line.promotionSavingMinor,
      );
      final configuredDiscount = organization.discountEnabled &&
              organization.discountValue > 0 &&
              (organization.discountType == 'PERCENTAGE' || subtotal > 0)
          ? SaleDiscountDraft(
              type: organization.discountType == 'PERCENTAGE'
                  ? SaleDiscountType.percentage
                  : SaleDiscountType.fixed,
              value: organization.discountType == 'PERCENTAGE'
                  ? organization.discountValue
                  : organization.discountValue > subtotal
                      ? subtotal
                      : organization.discountValue,
              reason: 'Default shop discount',
            )
          : null;
      final effectiveDiscount = draft.discount ?? configuredDiscount;
      final discount = SaleRules.discountAmount(
        subtotalMinor: subtotal,
        discount: effectiveDiscount,
      );
      final taxableMinor = subtotal - discount - promoTotal < 0
          ? 0
          : subtotal - discount - promoTotal;
      final tax = SaleRules.taxAmount(
        taxableMinor: taxableMinor,
        taxBasisPoints: organization.taxPercentageBasisPoints,
      );
      final total = taxableMinor + tax;
      final tenders = draft.payments.isEmpty
          ? draft.tenderedMinor > 0
              ? [
                  SalePaymentDraft(
                    paymentMethod: SalePaymentMethod.cash,
                    amountMinor: draft.tenderedMinor,
                  ),
                ]
              : const <SalePaymentDraft>[]
          : draft.payments;
      if (tenders.any((tender) => tender.amountMinor <= 0)) {
        throw const _SaleRuleException(
          'Every payment amount must be greater than zero.',
        );
      }
      final nonCashTendered = tenders
          .where((tender) => tender.paymentMethod != SalePaymentMethod.cash)
          .fold<int>(0, (sum, tender) => sum + tender.amountMinor);
      final totalTendered =
          tenders.fold<int>(0, (sum, tender) => sum + tender.amountMinor);
      if (totalTendered < total && draft.customerId == null) {
        throw const _SaleRuleException(
          'A customer is required to charge the remaining balance to account.',
        );
      }
      if (nonCashTendered > total) {
        throw const _SaleRuleException(
          'Non-cash payments cannot exceed the sale total.',
        );
      }
      var remainingCashToApply = total - nonCashTendered;
      final allocations = <_SalePaymentAllocation>[];
      for (final tender in tenders) {
        final applied = tender.paymentMethod == SalePaymentMethod.cash
            ? (tender.amountMinor < remainingCashToApply
                ? tender.amountMinor
                : remainingCashToApply)
            : tender.amountMinor;
        if (tender.paymentMethod == SalePaymentMethod.cash) {
          remainingCashToApply -= applied;
        }
        allocations.add(
          _SalePaymentAllocation(
            tender: tender,
            appliedMinor: applied,
            changeMinor: tender.amountMinor - applied,
          ),
        );
      }
      final change = allocations.fold<int>(
        0,
        (sum, allocation) => sum + allocation.changeMinor,
      );
      final lineDiscounts = SaleRules.allocateDiscountToLines(
        lineTotalsMinor: [
          for (final line in lineData)
            SaleRules.lineTotal(
              unitPriceMinor: line.unitPriceMinor,
              quantity: line.quantity,
            ),
        ],
        discountMinor: discount,
      );
      final saleId = _uuid.v4();
      final receiptNumber = _receiptNumber(now, saleId);

      final completed = await _database.transaction<CompletedSale>(() async {
        // Re-checked inside the write transaction so a membership change
        // between the first check and the write cannot slip through.
        await _branchAccess.require(
          userId: userId,
          organizationId: organizationId,
          branchId: draft.branchId,
          action: 'sell in this branch',
        );
        // Re-check the idempotency key inside the write transaction. SQLite's
        // unique constraint is the final backstop for repeated checkout calls.
        final duplicate = await _saleByIdempotencyKey(draft.idempotencyKey);
        if (duplicate != null) return _mapCompleted(duplicate);
        await _database.requireAccountingPeriodOpen(
          organizationId: organizationId,
          occurredAt: now,
        );
        if (draft.discount != null && discount > 0) {
          await _enforceDiscountCap(
            organizationId: organizationId,
            userId: userId,
            subtotalMinor: subtotal,
            discountMinor: discount,
          );
        }
        final shiftId = await ShiftAttribution(_database).openShiftIdFor(
          organizationId: organizationId,
          branchId: draft.branchId,
          userId: userId,
          at: now,
        );
        final settings = await OrganizationSettingsRepositoryImpl(_database)
            .read(organizationId);
        if (settings.requireOpenShiftForCash &&
            shiftId == null &&
            allocations.any(
              (allocation) =>
                  allocation.tender.paymentMethod == SalePaymentMethod.cash &&
                  allocation.appliedMinor > 0,
            )) {
          throw const _SaleRuleException(
            'Open a cash shift before accepting a cash payment.',
          );
        }
        final unpaidMinor = total > totalTendered ? total - totalTendered : 0;
        if (unpaidMinor > 0) {
          final customer = await (_database.select(_database.customers)
                ..where(
                  (row) =>
                      row.id.equals(draft.customerId!) &
                      row.organizationId.equals(organizationId) &
                      row.isActive.equals(true) &
                      row.deletedAt.isNull(),
                ))
              .getSingleOrNull();
          if (customer == null) {
            throw const _SaleRuleException(
              'Select an active customer for credit.',
            );
          }
          if (customer.creditLimitMinor <= 0) {
            throw const _SaleRuleException(
              'This customer is not enabled for account credit.',
            );
          }
          final balanceExpression =
              _database.customerTransactions.amountMinor.sum();
          final balanceRow =
              await (_database.selectOnly(_database.customerTransactions)
                    ..addColumns([balanceExpression])
                    ..where(
                      _database.customerTransactions.organizationId
                              .equals(organizationId) &
                          _database.customerTransactions.customerId
                              .equals(customer.id),
                    ))
                  .getSingle();
          final currentBalance = balanceRow.read(balanceExpression) ?? 0;
          if (currentBalance + unpaidMinor > customer.creditLimitMinor) {
            throw const _SaleRuleException(
              'The remaining balance would exceed the customer credit limit.',
            );
          }
        }

        await _database.into(_database.sales).insert(
              SalesCompanion.insert(
                id: saleId,
                organizationId: organizationId,
                branchId: draft.branchId,
                receiptNumber: receiptNumber,
                customerId: Value(draft.customerId),
                currencyCode: Value(organization.currencyCode),
                subtotalMinor: subtotal,
                discountMinor: Value(discount),
                taxMinor: Value(tax),
                totalMinor: total,
                amountPaidMinor: totalTendered - change,
                changeMinor: Value(change),
                note: Value(_nullableTrim(draft.note)),
                idempotencyKey: draft.idempotencyKey,
                createdBy: userId,
                deviceId: Value(deviceId),
                shiftId: Value(shiftId),
                priceListId: Value(draft.priceListId),
                completedAt: Value(now),
                createdAt: Value(now),
                updatedAt: Value(now),
              ),
            );

        for (var index = 0; index < lineData.length; index++) {
          final line = lineData[index];
          final level = await (_database.select(_database.inventoryLevels)
                ..where(
                  (inventory) =>
                      inventory.branchId.equals(draft.branchId) &
                      inventory.productVariantId.equals(line.variant.id),
                ))
              .getSingleOrNull();
          final current = level?.quantityOnHand ?? 0;
          if (current < line.quantity) {
            throw _SaleRuleException(
              'Insufficient stock for ${line.displayName}. '
              'Available: $current.',
            );
          }
          final next = StockRules.quantityAfter(
            currentQuantity: current,
            quantityDelta: -line.quantity,
          );
          final itemId = _uuid.v4();
          final lineTotal = SaleRules.lineTotal(
            unitPriceMinor: line.unitPriceMinor,
            quantity: line.quantity,
          );

          await _database.into(_database.saleItems).insert(
                SaleItemsCompanion.insert(
                  id: itemId,
                  saleId: saleId,
                  productVariantId: line.variant.id,
                  productName: line.product.name,
                  variantName: Value(line.variant.name),
                  sku: line.variant.sku,
                  barcode: Value(line.barcode),
                  quantity: line.quantity,
                  unitPriceMinor: line.unitPriceMinor,
                  unitCostMinor: line.variant.costPriceMinor,
                  lineDiscountMinor: Value(lineDiscounts[index]),
                  promotionId: Value(line.promotionId),
                  promotionSavingMinor: Value(line.promotionSavingMinor),
                  lineTotalMinor: lineTotal,
                ),
              );

          if (level == null) {
            await _database.into(_database.inventoryLevels).insert(
                  InventoryLevelsCompanion.insert(
                    id: _uuid.v4(),
                    organizationId: organizationId,
                    branchId: draft.branchId,
                    productVariantId: line.variant.id,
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
                  branchId: draft.branchId,
                  productVariantId: line.variant.id,
                  movementType: StockMovementType.saleIssued.code,
                  quantityDelta: -line.quantity,
                  quantityAfter: next,
                  referenceType: const Value('sale'),
                  referenceId: Value(saleId),
                  createdBy: Value(userId),
                  deviceId: Value(deviceId),
                  idempotencyKey: Value('sale:$saleId:item:$index'),
                  createdAt: Value(now),
                ),
              );
        }

        if (effectiveDiscount case final discountDraft?) {
          await _database.into(_database.saleDiscounts).insert(
                SaleDiscountsCompanion.insert(
                  id: _uuid.v4(),
                  saleId: saleId,
                  discountType: discountDraft.type.code,
                  value: discountDraft.value,
                  amountMinor: discount,
                  reason: Value(_nullableTrim(discountDraft.reason)),
                  authorizedBy: userId,
                ),
              );
        }
        for (var index = 0; index < allocations.length; index++) {
          final allocation = allocations[index];
          if (allocation.appliedMinor == 0) continue;
          await _database.into(_database.salePayments).insert(
                SalePaymentsCompanion.insert(
                  id: _uuid.v4(),
                  saleId: saleId,
                  amountMinor: allocation.appliedMinor,
                  tenderedMinor: allocation.tender.amountMinor,
                  changeMinor: Value(allocation.changeMinor),
                  paymentMethod: Value(allocation.tender.paymentMethod.code),
                  reference: Value(_nullableTrim(allocation.tender.reference)),
                  paidAt: Value(now),
                  createdBy: userId,
                ),
              );
          await _database.into(_database.financialTransactions).insert(
                FinancialTransactionsCompanion.insert(
                  id: _uuid.v4(),
                  organizationId: organizationId,
                  branchId: Value(draft.branchId),
                  transactionType: 'sale_payment',
                  referenceType: const Value('sale'),
                  referenceId: Value(saleId),
                  amountMinor: allocation.appliedMinor,
                  paymentMethod: Value(allocation.tender.paymentMethod.code),
                  idempotencyKey: 'sale:$saleId:payment:$index',
                  createdBy: Value(userId),
                  shiftId: Value(shiftId),
                  occurredAt: now,
                ),
              );
        }
        if (unpaidMinor > 0 && draft.customerId != null) {
          final balanceExpression =
              _database.customerTransactions.amountMinor.sum();
          final balanceRow =
              await (_database.selectOnly(_database.customerTransactions)
                    ..addColumns([balanceExpression])
                    ..where(
                      _database.customerTransactions.organizationId
                              .equals(organizationId) &
                          _database.customerTransactions.customerId
                              .equals(draft.customerId!),
                    ))
                  .getSingle();
          final balanceAfter =
              (balanceRow.read(balanceExpression) ?? 0) + unpaidMinor;
          await _database.into(_database.customerTransactions).insert(
                CustomerTransactionsCompanion.insert(
                  id: _uuid.v4(),
                  organizationId: organizationId,
                  customerId: draft.customerId!,
                  transactionType: 'sale_credit',
                  referenceType: const Value('sale'),
                  referenceId: Value(saleId),
                  amountMinor: unpaidMinor,
                  balanceAfterMinor: balanceAfter,
                  note: Value('Credit balance for $receiptNumber'),
                  createdBy: Value(userId),
                  createdAt: Value(now),
                ),
              );
          await AuditEventWriter(_database).record(
            organizationId: organizationId,
            branchId: draft.branchId,
            actorUserId: userId,
            action: 'sale.credit_charged',
            entityType: 'sale',
            entityId: saleId,
            referenceType: 'customer',
            referenceId: draft.customerId,
            occurredAt: now,
            details: {'amount_minor': unpaidMinor},
          );
        }
        await _syncOutbox.enqueue(
          organizationId: organizationId,
          entityType: 'sale',
          entityId: saleId,
          operation: SyncOperation.upsert,
          payload: {
            'id': saleId,
            'receipt_number': receiptNumber,
            'branch_id': draft.branchId,
            'total_minor': total,
            'completed_at': now.toIso8601String(),
          },
          baseVersion: 0,
          localVersion: 1,
          deviceId: deviceId,
          userId: userId,
        );
        return CompletedSale(
          id: saleId,
          receiptNumber: receiptNumber,
          subtotalMinor: subtotal,
          discountMinor: discount,
          taxMinor: tax,
          totalMinor: total,
          amountPaidMinor: totalTendered - change,
          changeMinor: change,
          completedAt: now,
        );
      });
      return Success(completed);
    } on BranchAccessException catch (error) {
      return FailureResult(error.toFailure());
    } on _SaleRuleException catch (error) {
      return FailureResult(ValidationFailure(error.message));
    } on ArgumentError catch (error) {
      return FailureResult(ValidationFailure(error.message.toString()));
    } on StateError catch (error) {
      return FailureResult(ValidationFailure(error.message));
    } catch (error, stack) {
      AppLogger.error('Sale checkout failed', error: error, stackTrace: stack);
      return const FailureResult(
        DatabaseFailure('Could not complete the sale. Nothing was charged.'),
      );
    }
  }

  @override
  Stream<List<SaleSummary>> watchSales({
    required String organizationId,
    String? branchId,
    String query = '',
    DateTime? from,
    DateTime? through,
    int limit = 50,
    int offset = 0,
  }) {
    if (limit <= 0 || offset < 0) {
      throw ArgumentError('Sales history pagination values are invalid.');
    }
    final itemCount = _database.saleItems.quantity.sum();
    final select = _database.select(_database.sales).join([
      innerJoin(
        _database.users,
        _database.users.id.equalsExp(_database.sales.createdBy),
      ),
      leftOuterJoin(
        _database.customers,
        _database.customers.id.equalsExp(_database.sales.customerId),
      ),
      leftOuterJoin(
        _database.saleItems,
        _database.saleItems.saleId.equalsExp(_database.sales.id),
        useColumns: false,
      ),
    ])
      ..addColumns([itemCount])
      ..where(_database.sales.organizationId.equals(organizationId))
      ..groupBy([
        _database.sales.id,
        _database.users.id,
        _database.customers.id,
      ])
      ..orderBy([OrderingTerm.desc(_database.sales.completedAt)])
      ..limit(limit, offset: offset);
    if (branchId != null) {
      select.where(_database.sales.branchId.equals(branchId));
    }
    final normalized = query.trim();
    if (normalized.isNotEmpty) {
      select.where(
        _database.sales.receiptNumber.contains(normalized) |
            _database.users.displayName.contains(normalized) |
            _database.customers.name.contains(normalized),
      );
    }
    if (from != null) {
      select.where(_database.sales.completedAt.isBiggerOrEqualValue(from));
    }
    if (through != null) {
      select.where(_database.sales.completedAt.isSmallerThanValue(through));
    }
    return select.watch().map(
          (rows) => rows.map((result) {
            final sale = result.readTable(_database.sales);
            return SaleSummary(
              id: sale.id,
              receiptNumber: sale.receiptNumber,
              status: sale.status,
              totalMinor: sale.totalMinor,
              itemQuantity: result.read(itemCount) ?? 0,
              completedAt: sale.completedAt,
              cashierName: result.readTable(_database.users).displayName,
              customerName: result.readTableOrNull(_database.customers)?.name,
            );
          }).toList(),
        );
  }

  @override
  Stream<DailySalesSummary> watchDailySummary({
    required String organizationId,
    required String branchId,
    required DateTime day,
  }) {
    final start = DateTime(day.year, day.month, day.day);
    final end = start.add(const Duration(days: 1));
    final count = _database.sales.id.count();
    final revenue =
        (_database.sales.totalMinor - _database.sales.taxMinor).sum();
    final query = _database.selectOnly(_database.sales)
      ..addColumns([count, revenue])
      ..where(
        _database.sales.organizationId.equals(organizationId) &
            _database.sales.branchId.equals(branchId) &
            _database.sales.status.equals('completed') &
            _database.sales.completedAt.isBiggerOrEqualValue(start) &
            _database.sales.completedAt.isSmallerThanValue(end),
      );
    return query.watchSingle().map(
          (row) => DailySalesSummary(
            transactionCount: row.read(count) ?? 0,
            revenueMinor: row.read(revenue) ?? 0,
          ),
        );
  }

  @override
  Future<SaleReceipt?> saleReceipt({
    required String organizationId,
    required String saleId,
  }) async {
    final saleQuery = _database.select(_database.sales).join([
      innerJoin(
        _database.organizations,
        _database.organizations.id.equalsExp(_database.sales.organizationId),
      ),
      innerJoin(
        _database.branches,
        _database.branches.id.equalsExp(_database.sales.branchId),
      ),
      innerJoin(
        _database.users,
        _database.users.id.equalsExp(_database.sales.createdBy),
      ),
      leftOuterJoin(
        _database.customers,
        _database.customers.id.equalsExp(_database.sales.customerId),
      ),
    ])
      ..where(
        _database.sales.id.equals(saleId) &
            _database.sales.organizationId.equals(organizationId),
      );
    final result = await saleQuery.getSingleOrNull();
    if (result == null) return null;
    final sale = result.readTable(_database.sales);
    final rows = await (_database.select(_database.saleItems)
          ..where((item) => item.saleId.equals(saleId)))
        .get();
    final promoIds = {
      for (final row in rows)
        if (row.promotionId != null) row.promotionId!,
    };
    final promoNames = <String, String>{};
    if (promoIds.isNotEmpty) {
      final promos = await (_database.select(_database.promotions)
            ..where((row) => row.id.isIn(promoIds)))
          .get();
      for (final promo in promos) {
        promoNames[promo.id] = promo.name;
      }
    }
    return SaleReceipt(
      sale: _mapCompleted(sale),
      organizationName: result.readTable(_database.organizations).name,
      branchName: result.readTable(_database.branches).name,
      cashierName: result.readTable(_database.users).displayName,
      customerName: result.readTableOrNull(_database.customers)?.name,
      status: sale.status,
      voidReason: sale.voidReason,
      note: sale.note,
      lines: [
        for (final row in rows)
          SaleReceiptLine(
            productName: row.productName,
            variantName: row.variantName,
            sku: row.sku,
            barcode: row.barcode,
            quantity: row.quantity,
            unitPriceMinor: row.unitPriceMinor,
            lineTotalMinor: row.lineTotalMinor,
            promotionId: row.promotionId,
            promotionName:
                row.promotionId == null ? null : promoNames[row.promotionId],
            promotionSavingMinor: row.promotionSavingMinor,
          ),
      ],
    );
  }

  @override
  Future<Result<void>> voidSale({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String saleId,
    required String reason,
  }) async {
    final trimmedReason = reason.trim();
    if (trimmedReason.isEmpty) {
      return const FailureResult(
        ValidationFailure('A reason is required to void a sale.'),
      );
    }
    try {
      final sale = await (_database.select(_database.sales)
            ..where(
              (row) =>
                  row.id.equals(saleId) &
                  row.organizationId.equals(organizationId),
            ))
          .getSingleOrNull();
      if (sale == null) {
        return const FailureResult(NotFoundFailure('Sale not found.'));
      }
      await _branchAccess.require(
        userId: userId,
        organizationId: organizationId,
        branchId: sale.branchId,
        action: 'void sales in this branch',
      );
      if (!await PermissionCheck(_database).has(
        userId: userId,
        organizationId: organizationId,
        permissionCode: ZxPermission.voidSales.code,
      )) {
        return const FailureResult(
          PermissionFailure('You are not allowed to void sales.'),
        );
      }
      final now = DateTime.now();
      await _database.transaction(() async {
        final current = await (_database.select(_database.sales)
              ..where(
                (row) =>
                    row.id.equals(saleId) &
                    row.organizationId.equals(organizationId),
              ))
            .getSingle();
        // Idempotent: a repeated void call must not double-reverse anything.
        if (current.status == 'voided') return;
        if (current.status != 'completed') {
          throw const _SaleRuleException(
            'Only completed sales can be voided. Use returns instead.',
          );
        }
        final existingReturn = await (_database.select(_database.saleReturns)
              ..where((row) => row.saleId.equals(saleId))
              ..limit(1))
            .getSingleOrNull();
        if (existingReturn != null) {
          throw const _SaleRuleException(
            'This sale has returns. Use returns instead of voiding.',
          );
        }
        await _database.requireAccountingPeriodOpen(
          organizationId: organizationId,
          occurredAt: now,
        );
        // Cash reversals hit the shift open now, not the original sale's
        // shift, so the current drawer stays correct.
        final shiftId = await ShiftAttribution(_database).openShiftIdFor(
          organizationId: organizationId,
          branchId: current.branchId,
          userId: userId,
          at: now,
        );
        final payments =
            await (_database.select(_database.financialTransactions)
                  ..where(
                    (row) =>
                        row.referenceType.equals('sale') &
                        row.referenceId.equals(saleId) &
                        row.transactionType.equals('sale_payment'),
                  ))
                .get();
        var cashReversalMinor = 0;
        for (var index = 0; index < payments.length; index++) {
          final payment = payments[index];
          if (payment.paymentMethod == 'cash') {
            cashReversalMinor += payment.amountMinor;
          }
          await _database.into(_database.financialTransactions).insert(
                FinancialTransactionsCompanion.insert(
                  id: _uuid.v4(),
                  organizationId: organizationId,
                  branchId: Value(current.branchId),
                  transactionType: 'sale_void',
                  referenceType: const Value('sale'),
                  referenceId: Value(saleId),
                  amountMinor: -payment.amountMinor,
                  paymentMethod: Value(payment.paymentMethod),
                  note: Value('Void reversal for ${current.receiptNumber}'),
                  idempotencyKey: 'sale_void:$saleId:payment:$index',
                  createdBy: Value(userId),
                  shiftId: Value(shiftId),
                  occurredAt: now,
                ),
              );
        }
        final items = await (_database.select(_database.saleItems)
              ..where((row) => row.saleId.equals(saleId)))
            .get();
        for (var index = 0; index < items.length; index++) {
          final item = items[index];
          final level = await (_database.select(_database.inventoryLevels)
                ..where(
                  (row) =>
                      row.branchId.equals(current.branchId) &
                      row.productVariantId.equals(item.productVariantId),
                ))
              .getSingleOrNull();
          final currentQuantity = level?.quantityOnHand ?? 0;
          final next = StockRules.quantityAfter(
            currentQuantity: currentQuantity,
            quantityDelta: item.quantity,
          );
          if (level == null) {
            await _database.into(_database.inventoryLevels).insert(
                  InventoryLevelsCompanion.insert(
                    id: _uuid.v4(),
                    organizationId: organizationId,
                    branchId: current.branchId,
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
                  branchId: current.branchId,
                  productVariantId: item.productVariantId,
                  movementType: StockMovementType.voidRestock.code,
                  quantityDelta: item.quantity,
                  quantityAfter: next,
                  referenceType: const Value('sale'),
                  referenceId: Value(saleId),
                  reason: const Value('Void restock'),
                  createdBy: Value(userId),
                  deviceId: Value(deviceId),
                  idempotencyKey: Value('sale_void:$saleId:item:$index'),
                  createdAt: Value(now),
                ),
              );
        }
        var creditReversedMinor = 0;
        if (current.customerId != null) {
          final creditRows =
              await (_database.select(_database.customerTransactions)
                    ..where(
                      (row) =>
                          row.referenceType.equals('sale') &
                          row.referenceId.equals(saleId) &
                          row.transactionType.equals('sale_credit'),
                    ))
                  .get();
          creditReversedMinor = creditRows.fold<int>(
            0,
            (sum, row) => sum + row.amountMinor,
          );
          if (creditReversedMinor > 0) {
            final balanceExpression =
                _database.customerTransactions.amountMinor.sum();
            final balanceRow =
                await (_database.selectOnly(_database.customerTransactions)
                      ..addColumns([balanceExpression])
                      ..where(
                        _database.customerTransactions.organizationId
                                .equals(organizationId) &
                            _database.customerTransactions.customerId
                                .equals(current.customerId!),
                      ))
                    .getSingle();
            final balanceAfter =
                (balanceRow.read(balanceExpression) ?? 0) - creditReversedMinor;
            await _database.into(_database.customerTransactions).insert(
                  CustomerTransactionsCompanion.insert(
                    id: _uuid.v4(),
                    organizationId: organizationId,
                    customerId: current.customerId!,
                    transactionType: 'sale_void',
                    referenceType: const Value('sale'),
                    referenceId: Value(saleId),
                    amountMinor: -creditReversedMinor,
                    balanceAfterMinor: balanceAfter,
                    note: Value('Void reversal for ${current.receiptNumber}'),
                    createdBy: Value(userId),
                    shiftId: Value(shiftId),
                    createdAt: Value(now),
                  ),
                );
          }
        }
        await (_database.update(_database.sales)
              ..where((row) => row.id.equals(saleId)))
            .write(
          SalesCompanion(
            status: const Value('voided'),
            voidReason: Value(trimmedReason),
            voidedBy: Value(userId),
            voidedAt: Value(now),
            updatedAt: Value(now),
            version: Value(current.version + 1),
          ),
        );
        await AuditEventWriter(_database).record(
          organizationId: organizationId,
          branchId: current.branchId,
          actorUserId: userId,
          action: 'SALE_VOID',
          entityType: 'sale',
          entityId: saleId,
          referenceType: 'customer',
          referenceId: current.customerId,
          occurredAt: now,
          details: {
            'total_minor': current.totalMinor,
            'cash_reversal_minor': cashReversalMinor,
            'credit_reversed_minor': creditReversedMinor,
            'restock_lines': items.length,
          },
        );
        await _syncOutbox.enqueue(
          organizationId: organizationId,
          entityType: 'sale',
          entityId: saleId,
          operation: SyncOperation.upsert,
          payload: {
            'id': saleId,
            'receipt_number': current.receiptNumber,
            'status': 'voided',
            'total_minor': current.totalMinor,
            'voided_at': now.toIso8601String(),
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
    } on _SaleRuleException catch (error) {
      return FailureResult(ValidationFailure(error.message));
    } on StateError catch (error) {
      return FailureResult(ValidationFailure(error.message));
    } catch (error, stack) {
      AppLogger.error('Sale void failed', error: error, stackTrace: stack);
      return const FailureResult(
        DatabaseFailure('Could not void the sale. Nothing was changed.'),
      );
    }
  }

  /// Manual discounts are capped per role (owners exempt). Enforced here in
  /// the write path so a bypassed UI cannot exceed the cap.
  Future<void> _enforceDiscountCap({
    required String organizationId,
    required String userId,
    required int subtotalMinor,
    required int discountMinor,
  }) async {
    final membership = await (_database.select(_database.memberships)
          ..where(
            (row) =>
                row.userId.equals(userId) &
                row.organizationId.equals(organizationId) &
                row.status.equals('active') &
                row.deletedAt.isNull(),
          ))
        .getSingleOrNull();
    if (membership != null && membership.isOwner) return;
    final settings = await OrganizationSettingsRepositoryImpl(_database)
        .read(organizationId);
    final managesShifts = await PermissionCheck(_database).has(
      userId: userId,
      organizationId: organizationId,
      permissionCode: ZxPermission.manageShifts.code,
    );
    final capBasisPoints = settings.discountCapBasisPoints(
      isOwner: false,
      managesShifts: managesShifts,
    );
    if (subtotalMinor <= 0) return;
    // Ceiling so a fixed amount just over the cap cannot slip through.
    final effectiveBasisPoints =
        (discountMinor * 10000 + subtotalMinor - 1) ~/ subtotalMinor;
    if (effectiveBasisPoints > capBasisPoints) {
      final capPercent = capBasisPoints / 100;
      throw _SaleRuleException(
        'This discount exceeds your limit of '
        '${capPercent.toStringAsFixed(capPercent.truncateToDouble() == capPercent ? 0 : 1)}%. '
        'Ask a manager to apply a larger discount.',
      );
    }
  }

  Future<SaleRow?> _saleByIdempotencyKey(String key) =>
      (_database.select(_database.sales)
            ..where((sale) => sale.idempotencyKey.equals(key)))
          .getSingleOrNull();

  Future<Map<String, int>> _priceListPrices(
    String organizationId,
    String priceListId,
  ) async {
    final list = await (_database.select(_database.priceLists)
          ..where(
            (row) =>
                row.id.equals(priceListId) &
                row.organizationId.equals(organizationId) &
                row.deletedAt.isNull(),
          ))
        .getSingleOrNull();
    if (list == null) {
      throw const _SaleRuleException(
        'The selected price list is no longer available.',
      );
    }
    final items = await (_database.select(_database.priceListItems)
          ..where((row) => row.priceListId.equals(priceListId)))
        .get();
    return {for (final item in items) item.variantId: item.priceMinor};
  }

  Future<List<Promotion>> _activePromotions(String organizationId) async {
    final promoRows = await (_database.select(_database.promotions)
          ..where(
            (row) =>
                row.organizationId.equals(organizationId) &
                row.isActive.equals(true) &
                row.deletedAt.isNull(),
          ))
        .get();
    final promotions = <Promotion>[];
    for (final row in promoRows) {
      final tierRows = await (_database.select(_database.promotionTiers)
            ..where((tier) => tier.promotionId.equals(row.id))
            ..orderBy([(tier) => OrderingTerm.asc(tier.minQty)]))
          .get();
      promotions.add(
        Promotion(
          id: row.id,
          name: row.name,
          type: PromotionType.fromCode(row.type),
          scope: PromotionScope.fromCode(row.scope),
          scopeId: row.scopeId,
          startsAt: row.startsAt,
          endsAt: row.endsAt,
          isActive: row.isActive,
          priority: row.priority,
          tiers: [
            for (final tier in tierRows)
              PromotionTier(
                id: tier.id,
                minQty: tier.minQty,
                value: tier.value,
              ),
          ],
        ),
      );
    }
    return promotions;
  }

  Future<_CheckedSaleLine> _loadSaleLine(
    String organizationId,
    SaleLineDraft draft, {
    required DateTime now,
    required Map<String, int> priceListPrices,
    required List<Promotion> promotions,
  }) async {
    if (draft.quantity <= 0) {
      throw const _SaleRuleException(
        'Sale quantities must be greater than zero.',
      );
    }
    final query = _database.select(_database.productVariants).join([
      innerJoin(
        _database.products,
        _database.products.id.equalsExp(_database.productVariants.productId),
      ),
      leftOuterJoin(
        _database.barcodes,
        _database.barcodes.productVariantId
                .equalsExp(_database.productVariants.id) &
            _database.barcodes.isPrimary.equals(true) &
            _database.barcodes.deletedAt.isNull(),
      ),
    ])
      ..where(
        _database.productVariants.id.equals(draft.variantId) &
            _database.productVariants.organizationId.equals(organizationId) &
            _database.productVariants.isActive.equals(true) &
            _database.productVariants.deletedAt.isNull() &
            _database.products.isActive.equals(true) &
            _database.products.deletedAt.isNull(),
      );
    final result = await query.getSingleOrNull();
    if (result == null) {
      throw const _SaleRuleException(
        'A selected product is no longer available.',
      );
    }
    final variant = result.readTable(_database.productVariants);
    final product = result.readTable(_database.products);
    final resolvedPrice = PriceResolver.resolve(
      baseSellingPriceMinor: variant.sellingPriceMinor,
      listItemPriceMinor: priceListPrices[variant.id],
    );
    if (draft.unitPriceMinor != resolvedPrice) {
      throw _SaleRuleException(
        '${product.name} has a new price. '
        'Refresh the cart and try again.',
      );
    }
    final promotion = PromotionRules.bestPromotion(
      promotions: promotions,
      productId: product.id,
      categoryId: product.categoryId,
      quantity: draft.quantity,
      unitPriceMinor: resolvedPrice,
      now: now,
    );
    return _CheckedSaleLine(
      variant: variant,
      product: product,
      barcode: result.readTableOrNull(_database.barcodes)?.code,
      quantity: draft.quantity,
      unitPriceMinor: resolvedPrice,
      promotionId: promotion?.promotionId,
      promotionSavingMinor: promotion?.savingMinor ?? 0,
    );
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
      throw const _SaleRuleException(
        'The selected branch is not available for this business.',
      );
    }
  }

  Future<void> _validateCustomer(
    String organizationId,
    String customerId,
  ) async {
    final customer = await (_database.select(_database.customers)
          ..where(
            (row) =>
                row.id.equals(customerId) &
                row.organizationId.equals(organizationId) &
                row.isActive.equals(true) &
                row.deletedAt.isNull(),
          ))
        .getSingleOrNull();
    if (customer == null) {
      throw const _SaleRuleException(
        'The selected customer is not available for this business.',
      );
    }
  }

  CompletedSale _mapCompleted(SaleRow row) => CompletedSale(
        id: row.id,
        receiptNumber: row.receiptNumber,
        subtotalMinor: row.subtotalMinor,
        discountMinor: row.discountMinor,
        taxMinor: row.taxMinor,
        totalMinor: row.totalMinor,
        amountPaidMinor: row.amountPaidMinor,
        changeMinor: row.changeMinor,
        completedAt: row.completedAt,
      );

  String _receiptNumber(DateTime now, String saleId) {
    String pad(int value, int width) => value.toString().padLeft(width, '0');
    return 'ZM-${now.year}${pad(now.month, 2)}${pad(now.day, 2)}-'
        '${pad(now.hour, 2)}${pad(now.minute, 2)}${pad(now.second, 2)}-'
        '${saleId.substring(0, 6).toUpperCase()}';
  }

  String? _nullableTrim(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }
}

class _SalePaymentAllocation {
  const _SalePaymentAllocation({
    required this.tender,
    required this.appliedMinor,
    required this.changeMinor,
  });

  final SalePaymentDraft tender;
  final int appliedMinor;
  final int changeMinor;
}

class _CheckedSaleLine {
  const _CheckedSaleLine({
    required this.variant,
    required this.product,
    required this.quantity,
    required this.unitPriceMinor,
    this.barcode,
    this.promotionId,
    this.promotionSavingMinor = 0,
  });

  final ProductVariantRow variant;
  final ProductRow product;
  final int quantity;
  final int unitPriceMinor;
  final String? barcode;
  final String? promotionId;
  final int promotionSavingMinor;

  String get displayName => variant.name == null || variant.name!.trim().isEmpty
      ? product.name
      : '${product.name} · ${variant.name}';
}

class _SaleRuleException implements Exception {
  const _SaleRuleException(this.message);
  final String message;
}
