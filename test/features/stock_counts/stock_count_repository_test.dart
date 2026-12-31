@Tags(['database'])
library;

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zaymax/core/database/app_database.dart';
import 'package:zaymax/core/errors/app_failure.dart';
import 'package:zaymax/core/utils/result.dart';
import 'package:zaymax/features/inventory/data/inventory_repository_impl.dart';
import 'package:zaymax/features/inventory/domain/entities/inventory_entities.dart';
import 'package:zaymax/features/settings/domain/entities/organization_settings_entities.dart';
import 'package:zaymax/features/stock_counts/data/stock_count_repository_impl.dart';
import 'package:zaymax/features/stock_counts/domain/entities/stock_count_entities.dart';

/// Requires a native sqlite3 library. Run with `flutter test --tags database`.
void main() {
  late AppDatabase database;
  late StockCountRepositoryImpl repository;
  late InventoryRepositoryImpl inventory;

  const org = 'org-1';
  const user = 'user-1';
  const branch = 'branch-main';
  const device = 'device-1';
  const variantA = 'variant-a';
  const variantB = 'variant-b';
  const variantC = 'variant-c';

  Future<void> setLevel(String variantId, int quantity) async {
    final existing = await (database.select(database.inventoryLevels)
          ..where(
            (row) =>
                row.branchId.equals(branch) &
                row.productVariantId.equals(variantId),
          ))
        .getSingleOrNull();
    if (existing == null) {
      await database.into(database.inventoryLevels).insert(
            InventoryLevelsCompanion.insert(
              id: 'level-$variantId',
              organizationId: org,
              branchId: branch,
              productVariantId: variantId,
              quantityOnHand: Value(quantity),
            ),
          );
    } else {
      await (database.update(database.inventoryLevels)
            ..where((row) => row.id.equals(existing.id)))
          .write(InventoryLevelsCompanion(quantityOnHand: Value(quantity)));
    }
  }

  Future<int> levelOf(String variantId) async {
    final row = await (database.select(database.inventoryLevels)
          ..where(
            (row) =>
                row.branchId.equals(branch) &
                row.productVariantId.equals(variantId),
          ))
        .getSingleOrNull();
    return row?.quantityOnHand ?? 0;
  }

  Future<void> setSetting(String key, String value) =>
      database.into(database.organizationSettings).insertOnConflictUpdate(
            OrganizationSettingsCompanion.insert(
              organizationId: org,
              key: key,
              value: value,
            ),
          );

  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    repository = StockCountRepositoryImpl(database);
    inventory = InventoryRepositoryImpl(database);

    await database.into(database.users).insert(
          UsersCompanion.insert(
            id: user,
            username: 'owner',
            displayName: 'Owner',
            passwordHash: 'x',
          ),
        );
    await database.into(database.organizations).insert(
          OrganizationsCompanion.insert(
            id: org,
            name: org,
            ownerUserId: user,
          ),
        );
    await database.into(database.memberships).insert(
          MembershipsCompanion.insert(
            id: 'membership-owner',
            userId: user,
            organizationId: org,
            isOwner: const Value(true),
          ),
        );
    await database.into(database.branches).insert(
          BranchesCompanion.insert(
            id: branch,
            organizationId: org,
            name: 'Main',
            isMain: const Value(true),
          ),
        );
    await database.into(database.units).insert(
          UnitsCompanion.insert(
            id: 'unit-1',
            organizationId: org,
            name: 'Piece',
            symbol: 'pcs',
          ),
        );
    await database.into(database.categories).insert(
          CategoriesCompanion.insert(
            id: 'cat-1',
            organizationId: org,
            name: 'Beverages',
          ),
        );
    await database.into(database.products).insert(
          ProductsCompanion.insert(
            id: 'product-a',
            organizationId: org,
            name: 'Product A',
            unitId: 'unit-1',
            categoryId: const Value('cat-1'),
          ),
        );
    await database.into(database.products).insert(
          ProductsCompanion.insert(
            id: 'product-b',
            organizationId: org,
            name: 'Product B',
            unitId: 'unit-1',
          ),
        );
    await database.into(database.productVariants).insert(
          ProductVariantsCompanion.insert(
            id: variantA,
            organizationId: org,
            productId: 'product-a',
            sku: 'SKU-A',
            costPriceMinor: 1000,
            sellingPriceMinor: 2000,
          ),
        );
    await database.into(database.productVariants).insert(
          ProductVariantsCompanion.insert(
            id: variantB,
            organizationId: org,
            productId: 'product-b',
            sku: 'SKU-B',
            costPriceMinor: 500,
            sellingPriceMinor: 1000,
          ),
        );
    await database.into(database.productVariants).insert(
          ProductVariantsCompanion.insert(
            id: variantC,
            organizationId: org,
            productId: 'product-b',
            sku: 'SKU-C',
            costPriceMinor: 100,
            sellingPriceMinor: 300,
          ),
        );
    await setLevel(variantA, 10);
    await setLevel(variantB, 4);
  });

  tearDown(() => database.close());

  test('count lifecycle snapshots, submits and approves through the ledger',
      () async {
    final created = await repository.createSheet(
      organizationId: org,
      userId: user,
      deviceId: device,
      draft: const StockCountDraft(
        branchId: branch,
        scopeType: StockCountScope.all,
        scopeDescription: 'Cycle count',
      ),
    );
    final sheetId = (created as Success<String>).value;

    final initial = (await repository
        .watchSheetDetail(organizationId: org, sheetId: sheetId)
        .first)!;
    expect(initial.summary.status, StockCountStatus.draft);
    // variantC has no inventory level yet, so it snapshots at zero.
    expect(initial.lines, hasLength(3));
    final lineA = initial.lines.firstWhere(
      (line) => line.variantId == variantA,
    );
    expect(lineA.systemQtySnapshot, 10);
    expect(lineA.unitCostMinorSnapshot, 1000);
    expect(lineA.abcClass.code, 'C');

    final saved = await repository.saveCounts(
      organizationId: org,
      userId: user,
      deviceId: device,
      sheetId: sheetId,
      counts: const [
        StockCountCountInput(variantId: variantA, countedQty: 8),
        StockCountCountInput(variantId: variantB, countedQty: 4),
        StockCountCountInput(variantId: variantC, countedQty: 0),
      ],
    );
    expect(saved, isA<Success<void>>());
    final counting = (await repository
        .watchSheetDetail(organizationId: org, sheetId: sheetId)
        .first)!;
    expect(counting.summary.status, StockCountStatus.counting);
    expect(counting.summary.countedLineCount, 3);
    expect(counting.summary.differingLineCount, 1);
    expect(counting.summary.totalVarianceValueMinor, 2000);

    final submitted = await repository.submitSheet(
      organizationId: org,
      userId: user,
      deviceId: device,
      sheetId: sheetId,
    );
    expect(submitted, isA<Success<StockCountApprovalResult?>>());
    expect((submitted as Success<StockCountApprovalResult?>).value, isNull);
    final pending = (await repository
        .watchSheetDetail(organizationId: org, sheetId: sheetId)
        .first)!;
    expect(pending.summary.status, StockCountStatus.submitted);

    final approved = await repository.approveSheet(
      organizationId: org,
      userId: user,
      deviceId: device,
      sheetId: sheetId,
    );
    final result = (approved as Success<StockCountApprovalResult>).value;
    expect(result.adjustedLineCount, 1);
    expect(result.totalVarianceValueMinor, 2000);
    expect(result.autoApproved, isFalse);
    expect(result.hasDrift, isFalse);

    expect(await levelOf(variantA), 8);
    expect(await levelOf(variantB), 4);
    expect(await levelOf(variantC), 0);

    final adjustments = await database.select(database.stockAdjustments).get();
    expect(adjustments, hasLength(1));
    expect(adjustments.single.reasonCode, 'count_correction');
    final items = await database.select(database.stockAdjustmentItems).get();
    expect(items, hasLength(1));
    expect(items.single.productVariantId, variantA);
    expect(items.single.previousQuantity, 10);
    expect(items.single.countedQuantity, 8);
    expect(items.single.quantityDelta, -2);

    final movement = await (database.select(database.stockMovements)
          ..where((row) => row.productVariantId.equals(variantA)))
        .getSingle();
    expect(movement.reasonCode, 'count_correction');
    expect(movement.quantityDelta, -2);
    expect(movement.quantityAfter, 8);
    expect(movement.idempotencyKey, 'stock_count:$sheetId:$variantA');

    final audits = await database.select(database.auditEvents).get();
    final actions = audits.map((event) => event.action).toSet();
    expect(
      actions,
      containsAll([
        'STOCK_COUNT_CREATED',
        'STOCK_COUNT_COUNTS_SAVED',
        'STOCK_COUNT_SUBMITTED',
        'STOCK_ADJUSTMENT_CREATED',
        'STOCK_COUNT_APPROVED',
      ]),
    );
    final outbox = await database.customSelect(
      'SELECT local_version FROM sync_outbox WHERE entity_id = ?',
      variables: [Variable.withString(sheetId)],
    ).get();
    expect(
      outbox.map((row) => row.read<int>('local_version')).toSet(),
      containsAll([1, 2, 3, 4]),
    );

    final finalSheet = (await repository
        .watchSheetDetail(organizationId: org, sheetId: sheetId)
        .first)!;
    expect(finalSheet.summary.status, StockCountStatus.approved);
    expect(finalSheet.summary.approvedByName, 'Owner');
  });

  test('cannot submit before every line is counted', () async {
    final created = await repository.createSheet(
      organizationId: org,
      userId: user,
      deviceId: device,
      draft: const StockCountDraft(
        branchId: branch,
        scopeType: StockCountScope.manual,
        scopeValue: null,
        scopeDescription: 'Partial count',
        variantIds: [variantA, variantB],
      ),
    );
    final sheetId = (created as Success<String>).value;
    await repository.saveCounts(
      organizationId: org,
      userId: user,
      deviceId: device,
      sheetId: sheetId,
      counts: const [
        StockCountCountInput(variantId: variantA, countedQty: 9),
      ],
    );
    final result = await repository.submitSheet(
      organizationId: org,
      userId: user,
      deviceId: device,
      sheetId: sheetId,
    );
    expect(result, isA<FailureResult<StockCountApprovalResult?>>());
    expect(
      (result as FailureResult<StockCountApprovalResult?>).failure,
      isA<ValidationFailure>(),
    );
  });

  test('rejecting requires a reason and never touches stock', () async {
    final created = await repository.createSheet(
      organizationId: org,
      userId: user,
      deviceId: device,
      draft: const StockCountDraft(
        branchId: branch,
        scopeType: StockCountScope.manual,
        scopeDescription: 'Reject me',
        variantIds: [variantA],
      ),
    );
    final sheetId = (created as Success<String>).value;
    await repository.saveCounts(
      organizationId: org,
      userId: user,
      deviceId: device,
      sheetId: sheetId,
      counts: const [
        StockCountCountInput(variantId: variantA, countedQty: 5),
      ],
    );
    await repository.submitSheet(
      organizationId: org,
      userId: user,
      deviceId: device,
      sheetId: sheetId,
    );

    final blank = await repository.rejectSheet(
      organizationId: org,
      userId: user,
      deviceId: device,
      sheetId: sheetId,
      reason: '   ',
    );
    expect(blank, isA<FailureResult<void>>());

    final rejected = await repository.rejectSheet(
      organizationId: org,
      userId: user,
      deviceId: device,
      sheetId: sheetId,
      reason: 'Wrong aisle counted',
    );
    expect(rejected, isA<Success<void>>());
    expect(await levelOf(variantA), 10);
    expect(await database.select(database.stockAdjustments).get(), isEmpty);
    expect(await database.select(database.stockMovements).get(), isEmpty);
    final detail = (await repository
        .watchSheetDetail(organizationId: org, sheetId: sheetId)
        .first)!;
    expect(detail.summary.status, StockCountStatus.rejected);
    expect(detail.summary.rejectReason, 'Wrong aisle counted');
  });

  test('auto-approval respects inclusive line, sheet and max-line thresholds',
      () async {
    await setSetting(
      OrgSettingKeys.stockCountAutoApproveLineValueMinor,
      '2000',
    );
    await setSetting(
      OrgSettingKeys.stockCountAutoApproveSheetValueMinor,
      '5000',
    );
    await setSetting(OrgSettingKeys.stockCountAutoApproveMaxLines, '2');

    // Exact line threshold (2 * 1000 = 2000) still auto-approves.
    final first = await repository.createSheet(
      organizationId: org,
      userId: user,
      deviceId: device,
      draft: const StockCountDraft(
        branchId: branch,
        scopeType: StockCountScope.manual,
        scopeDescription: 'Auto within threshold',
        variantIds: [variantA],
      ),
    );
    final firstId = (first as Success<String>).value;
    await repository.saveCounts(
      organizationId: org,
      userId: user,
      deviceId: device,
      sheetId: firstId,
      counts: const [
        StockCountCountInput(variantId: variantA, countedQty: 8),
      ],
    );
    final autoResult = await repository.submitSheet(
      organizationId: org,
      userId: user,
      deviceId: device,
      sheetId: firstId,
    );
    final autoApproval =
        (autoResult as Success<StockCountApprovalResult?>).value;
    expect(autoApproval, isNotNull);
    expect(autoApproval!.autoApproved, isTrue);
    expect(await levelOf(variantA), 8);
    expect(
      (await database.select(database.auditEvents).get())
          .map((event) => event.action),
      contains('STOCK_COUNT_AUTO_APPROVED'),
    );

    // Exceeding the per-line threshold awaits approval.
    final second = await repository.createSheet(
      organizationId: org,
      userId: user,
      deviceId: device,
      draft: const StockCountDraft(
        branchId: branch,
        scopeType: StockCountScope.manual,
        scopeDescription: 'Over line threshold',
        variantIds: [variantA],
      ),
    );
    final secondId = (second as Success<String>).value;
    await repository.saveCounts(
      organizationId: org,
      userId: user,
      deviceId: device,
      sheetId: secondId,
      counts: const [
        StockCountCountInput(variantId: variantA, countedQty: 5),
      ],
    );
    final pending = await repository.submitSheet(
      organizationId: org,
      userId: user,
      deviceId: device,
      sheetId: secondId,
    );
    expect((pending as Success<StockCountApprovalResult?>).value, isNull);
    expect(await levelOf(variantA), 8);

    // Exceeding the differing-lines cap also awaits approval.
    await setSetting(OrgSettingKeys.stockCountAutoApproveMaxLines, '1');
    final third = await repository.createSheet(
      organizationId: org,
      userId: user,
      deviceId: device,
      draft: const StockCountDraft(
        branchId: branch,
        scopeType: StockCountScope.manual,
        scopeDescription: 'Too many differing lines',
        variantIds: [variantA, variantB],
      ),
    );
    final thirdId = (third as Success<String>).value;
    await repository.saveCounts(
      organizationId: org,
      userId: user,
      deviceId: device,
      sheetId: thirdId,
      counts: const [
        StockCountCountInput(variantId: variantA, countedQty: 7),
        StockCountCountInput(variantId: variantB, countedQty: 3),
      ],
    );
    final pendingThird = await repository.submitSheet(
      organizationId: org,
      userId: user,
      deviceId: device,
      sheetId: thirdId,
    );
    expect(
      (pendingThird as Success<StockCountApprovalResult?>).value,
      isNull,
    );
  });

  test('approval reports drift and balances deltas against current stock',
      () async {
    final created = await repository.createSheet(
      organizationId: org,
      userId: user,
      deviceId: device,
      draft: const StockCountDraft(
        branchId: branch,
        scopeType: StockCountScope.manual,
        scopeDescription: 'Drift check',
        variantIds: [variantA],
      ),
    );
    final sheetId = (created as Success<String>).value;
    await repository.saveCounts(
      organizationId: org,
      userId: user,
      deviceId: device,
      sheetId: sheetId,
      counts: const [
        StockCountCountInput(variantId: variantA, countedQty: 8),
      ],
    );
    await repository.submitSheet(
      organizationId: org,
      userId: user,
      deviceId: device,
      sheetId: sheetId,
    );

    // Stock moved after the snapshot was taken (10 -> 7).
    await setLevel(variantA, 7);
    final approved = await repository.approveSheet(
      organizationId: org,
      userId: user,
      deviceId: device,
      sheetId: sheetId,
    );
    final result = (approved as Success<StockCountApprovalResult>).value;
    expect(result.hasDrift, isTrue);
    expect(result.driftedVariantLabels, ['Product A']);
    expect(result.adjustedLineCount, 1);
    expect(await levelOf(variantA), 8);
    final movement = await (database.select(database.stockMovements)
          ..where(
            (row) =>
                row.idempotencyKey.equals('stock_count:$sheetId:$variantA'),
          ))
        .getSingle();
    expect(movement.quantityDelta, 1);
    expect(movement.quantityAfter, 8);
  });

  test('approving an exact match records no adjustment or movement', () async {
    final created = await repository.createSheet(
      organizationId: org,
      userId: user,
      deviceId: device,
      draft: const StockCountDraft(
        branchId: branch,
        scopeType: StockCountScope.manual,
        scopeDescription: 'Exact',
        variantIds: [variantA],
      ),
    );
    final sheetId = (created as Success<String>).value;
    await repository.saveCounts(
      organizationId: org,
      userId: user,
      deviceId: device,
      sheetId: sheetId,
      counts: const [
        StockCountCountInput(variantId: variantA, countedQty: 10),
      ],
    );
    await repository.submitSheet(
      organizationId: org,
      userId: user,
      deviceId: device,
      sheetId: sheetId,
    );
    final approved = await repository.approveSheet(
      organizationId: org,
      userId: user,
      deviceId: device,
      sheetId: sheetId,
    );
    final result = (approved as Success<StockCountApprovalResult>).value;
    expect(result.adjustedLineCount, 0);
    expect(await database.select(database.stockAdjustments).get(), isEmpty);
    expect(await database.select(database.stockMovements).get(), isEmpty);
    expect(await levelOf(variantA), 10);
    final detail = (await repository
        .watchSheetDetail(organizationId: org, sheetId: sheetId)
        .first)!;
    expect(detail.summary.status, StockCountStatus.approved);
  });

  test('generateDueCounts groups due variants and only recreates when due',
      () async {
    final generated = await repository.generateDueCounts(
      organizationId: org,
      userId: user,
      deviceId: device,
      branchId: branch,
    );
    final ids = (generated as Success<List<String>>).value;
    // All zero-revenue variants classify as C, so one sheet is created.
    expect(ids, hasLength(1));
    final detail = (await repository
        .watchSheetDetail(organizationId: org, sheetId: ids.single)
        .first)!;
    expect(detail.summary.scopeType, StockCountScope.abcClass);
    expect(detail.summary.scopeValue, 'C');
    expect(detail.lines, hasLength(3));

    await repository.saveCounts(
      organizationId: org,
      userId: user,
      deviceId: device,
      sheetId: ids.single,
      counts: const [
        StockCountCountInput(variantId: variantA, countedQty: 10),
        StockCountCountInput(variantId: variantB, countedQty: 4),
        StockCountCountInput(variantId: variantC, countedQty: 0),
      ],
    );
    await repository.submitSheet(
      organizationId: org,
      userId: user,
      deviceId: device,
      sheetId: ids.single,
    );
    await repository.approveSheet(
      organizationId: org,
      userId: user,
      deviceId: device,
      sheetId: ids.single,
    );

    final again = await repository.generateDueCounts(
      organizationId: org,
      userId: user,
      deviceId: device,
      branchId: branch,
    );
    expect((again as Success<List<String>>).value, isEmpty);
  });

  test(
      'adjustment reason codes validate and persist on adjustments and movements',
      () async {
    Future<Result<String>> adjust({
      required String reason,
      String? reasonCode,
      String? note,
      int quantity = 7,
    }) =>
        inventory.applyAdjustment(
          organizationId: org,
          userId: user,
          deviceId: device,
          draft: StockAdjustmentDraft(
            branchId: branch,
            variantId: variantA,
            countedQuantity: quantity,
            reason: reason,
            reasonCode: reasonCode,
            note: note,
          ),
        );

    final invalid = await adjust(reason: 'Mystery', reasonCode: 'not_a_code');
    expect(invalid, isA<FailureResult<String>>());
    expect(
      (invalid as FailureResult<String>).failure,
      isA<ValidationFailure>(),
    );
    expect(await levelOf(variantA), 10);

    final otherNoNote = await adjust(reason: 'Other loss', reasonCode: 'other');
    expect(otherNoNote, isA<FailureResult<String>>());
    expect(await levelOf(variantA), 10);

    final spoilage = await adjust(
      reason: 'Spoiled batch',
      reasonCode: StockAdjustmentReasonCode.spoilageExpiry.code,
      note: 'Expired milk',
    );
    expect(spoilage, isA<Success<String>>());
    final spoilageId = (spoilage as Success<String>).value;
    expect(await levelOf(variantA), 7);
    final adjustment = await (database.select(database.stockAdjustments)
          ..where((row) => row.id.equals(spoilageId)))
        .getSingle();
    expect(adjustment.reasonCode, 'spoilage_expiry');
    final movement = await (database.select(database.stockMovements)
          ..where(
            (row) =>
                row.productVariantId.equals(variantA) &
                row.referenceId.equals(spoilageId),
          ))
        .getSingle();
    expect(movement.reasonCode, 'spoilage_expiry');

    // Legacy callers without a code keep the 'other' default.
    final legacy = await adjust(reason: 'Legacy reason', quantity: 6);
    expect(legacy, isA<Success<String>>());
    final legacyId = (legacy as Success<String>).value;
    final legacyAdjustment = await (database.select(database.stockAdjustments)
          ..where((row) => row.id.equals(legacyId)))
        .getSingle();
    expect(legacyAdjustment.reasonCode, 'other');
  });

  test('expiringStock returns in-stock variants expiring inside the window',
      () async {
    final now = DateTime.now();
    await (database.update(database.productVariants)
          ..where((row) => row.id.equals(variantA)))
        .write(
      ProductVariantsCompanion(
        hasExpiry: const Value(true),
        expiryDate: Value(now.add(const Duration(days: 5))),
      ),
    );
    await (database.update(database.productVariants)
          ..where((row) => row.id.equals(variantB)))
        .write(
      ProductVariantsCompanion(
        hasExpiry: const Value(true),
        expiryDate: Value(now.add(const Duration(days: 60))),
      ),
    );
    await (database.update(database.productVariants)
          ..where((row) => row.id.equals(variantC)))
        .write(
      ProductVariantsCompanion(
        hasExpiry: const Value(true),
        expiryDate: Value(now.add(const Duration(days: 2))),
      ),
    );

    final within30 = await inventory.expiringStock(
      organizationId: org,
      branchId: branch,
      withinDays: 30,
    );
    expect(within30.map((item) => item.variantId), [variantA]);
    expect(within30.single.hasExpiry, isTrue);

    final within90 = await inventory.expiringStock(
      organizationId: org,
      branchId: branch,
      withinDays: 90,
    );
    expect(within90.map((item) => item.variantId), [variantA, variantB]);
  });
}
