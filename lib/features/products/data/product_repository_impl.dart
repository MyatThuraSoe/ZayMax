import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/audit/audit_event_writer.dart';
import '../../../core/database/app_database.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/permissions/permission_check.dart';
import '../../../core/permissions/permissions.dart';
import '../../../core/sync/data/device_identity.dart';
import '../../../core/sync/data/sync_outbox_repository_impl.dart';
import '../../../core/sync/data/sync_outbox_writer.dart';
import '../../../core/sync/domain/sync_entities.dart';
import '../../../core/utils/result.dart';
import '../domain/entities/catalog_entities.dart';
import '../domain/repositories/product_repository.dart';

class _BarcodeConflictException implements Exception {
  const _BarcodeConflictException(this.sku);
  final String sku;
}

enum _LookupKind { category, brand, unit }

class ProductRepositoryImpl implements ProductRepository {
  ProductRepositoryImpl(this._database);

  final AppDatabase _database;
  final Uuid _uuid = const Uuid();

  @override
  Stream<List<ProductDetail>> watchProducts({
    required String organizationId,
    String query = '',
    String? categoryId,
    bool activeOnly = false,
  }) {
    final trimmed = query.trim().toLowerCase();

    final select = _database.select(_database.products).join([
      leftOuterJoin(
        _database.categories,
        _database.categories.id.equalsExp(_database.products.categoryId),
      ),
      leftOuterJoin(
        _database.brands,
        _database.brands.id.equalsExp(_database.products.brandId),
      ),
      innerJoin(
        _database.units,
        _database.units.id.equalsExp(_database.products.unitId),
      ),
    ])
      ..where(
        _database.products.organizationId.equals(organizationId) &
            _database.products.deletedAt.isNull(),
      )
      ..orderBy([OrderingTerm.asc(_database.products.name)]);

    if (categoryId != null) {
      select.where(_database.products.categoryId.equals(categoryId));
    }
    if (activeOnly) {
      select.where(_database.products.isActive.equals(true));
    }

    return select.watch().asyncMap((rows) async {
      final variantRows = await (_database.select(_database.productVariants)
            ..where(
              (t) =>
                  t.organizationId.equals(organizationId) &
                  t.deletedAt.isNull(),
            ))
          .get();
      final barcodeRows = await (_database.select(_database.barcodes)
            ..where(
              (t) =>
                  t.organizationId.equals(organizationId) &
                  t.deletedAt.isNull(),
            ))
          .get();
      final barcodeByVariant = <String, String>{
        for (final row in barcodeRows) row.productVariantId: row.code,
      };
      final variantsByProduct = <String, List<ProductVariantDetail>>{};
      for (final row in variantRows) {
        variantsByProduct
            .putIfAbsent(row.productId, () => [])
            .add(_mapVariant(row, barcodeByVariant[row.id]));
      }

      final products = <ProductDetail>[];
      for (final row in rows) {
        final product = row.readTable(_database.products);
        final variants = variantsByProduct[product.id] ?? const [];
        if (trimmed.isNotEmpty && !_matches(product.name, variants, trimmed)) {
          continue;
        }
        products.add(
          ProductDetail(
            id: product.id,
            name: product.name,
            description: product.description,
            unitId: product.unitId,
            unitName: row.readTable(_database.units).name,
            categoryId: product.categoryId,
            categoryName: row.readTableOrNull(_database.categories)?.name,
            brandId: product.brandId,
            brandName: row.readTableOrNull(_database.brands)?.name,
            hasVariants: product.hasVariants,
            isActive: product.isActive,
            variants: variants,
          ),
        );
      }
      return products;
    });
  }

  bool _matches(
    String name,
    List<ProductVariantDetail> variants,
    String query,
  ) {
    if (name.toLowerCase().contains(query)) return true;
    for (final variant in variants) {
      if (variant.sku.toLowerCase().contains(query)) return true;
      if ((variant.barcode ?? '').toLowerCase().contains(query)) return true;
      if ((variant.name ?? '').toLowerCase().contains(query)) return true;
    }
    return false;
  }

  @override
  Future<ProductDetail?> productById(String organizationId, String id) async {
    final product = await (_database.select(_database.products)
          ..where(
            (t) =>
                t.id.equals(id) &
                t.organizationId.equals(organizationId) &
                t.deletedAt.isNull(),
          ))
        .getSingleOrNull();
    if (product == null) return null;

    final unit = await (_database.select(_database.units)
          ..where((t) => t.id.equals(product.unitId)))
        .getSingle();
    final category = product.categoryId == null
        ? null
        : await (_database.select(_database.categories)
              ..where((t) => t.id.equals(product.categoryId!)))
            .getSingleOrNull();
    final brand = product.brandId == null
        ? null
        : await (_database.select(_database.brands)
              ..where((t) => t.id.equals(product.brandId!)))
            .getSingleOrNull();
    final variantRows = await (_database.select(_database.productVariants)
          ..where((t) => t.productId.equals(id) & t.deletedAt.isNull()))
        .get();
    final barcodeRows = await (_database.select(_database.barcodes)
          ..where(
            (t) =>
                t.organizationId.equals(organizationId) & t.deletedAt.isNull(),
          ))
        .get();
    final barcodeByVariant = <String, String>{
      for (final row in barcodeRows) row.productVariantId: row.code,
    };

    return ProductDetail(
      id: product.id,
      name: product.name,
      description: product.description,
      unitId: product.unitId,
      unitName: unit.name,
      categoryId: product.categoryId,
      categoryName: category?.name,
      brandId: product.brandId,
      brandName: brand?.name,
      hasVariants: product.hasVariants,
      isActive: product.isActive,
      variants: variantRows
          .map((row) => _mapVariant(row, barcodeByVariant[row.id]))
          .toList(),
    );
  }

  @override
  Future<ProductDetail?> productByVariantId(
    String organizationId,
    String variantId,
  ) async {
    final variant = await (_database.select(_database.productVariants)
          ..where(
            (t) =>
                t.id.equals(variantId) &
                t.organizationId.equals(organizationId) &
                t.deletedAt.isNull(),
          ))
        .getSingleOrNull();
    if (variant == null) return null;
    return productById(organizationId, variant.productId);
  }

  @override
  Future<ProductVariantDetail?> variantByBarcode(
    String organizationId,
    String barcode,
  ) async {
    final code = barcode.trim();
    if (code.isEmpty) return null;
    final barcodeRow = await (_database.select(_database.barcodes)
          ..where(
            (t) =>
                t.organizationId.equals(organizationId) &
                t.code.equals(code) &
                t.deletedAt.isNull(),
          ))
        .getSingleOrNull();
    if (barcodeRow == null) return null;
    final variant = await (_database.select(_database.productVariants)
          ..where((t) => t.id.equals(barcodeRow.productVariantId)))
        .getSingleOrNull();
    return variant == null ? null : _mapVariant(variant, barcodeRow.code);
  }

  @override
  Future<Result<String>> saveProduct({
    required String organizationId,
    required String userId,
    required ProductDraft draft,
  }) async {
    final name = draft.name.trim();
    if (name.isEmpty) {
      return const FailureResult(
        ValidationFailure('Product name is required.'),
      );
    }
    if (draft.unitId.isEmpty) {
      return const FailureResult(
        ValidationFailure('Select a unit of measure.'),
      );
    }
    if (draft.variants.isEmpty) {
      return const FailureResult(
        ValidationFailure('Add at least one sellable variant.'),
      );
    }
    for (final variant in draft.variants) {
      if (variant.sku.trim().isEmpty) {
        return const FailureResult(
          ValidationFailure('Every variant needs a SKU.'),
        );
      }
      if (variant.sellingPriceMinor < 0 || variant.costPriceMinor < 0) {
        return const FailureResult(
          ValidationFailure('Prices cannot be negative.'),
        );
      }
    }
    final skus = draft.variants.map((v) => v.sku.trim().toUpperCase()).toList();
    if (skus.toSet().length != skus.length) {
      return const FailureResult(
        ValidationFailure('Variant SKUs must be unique within the product.'),
      );
    }
    final seenBarcodes = <String>{};
    for (final variant in draft.variants) {
      final code = variant.barcode?.trim() ?? '';
      if (code.isEmpty) continue;
      if (!seenBarcodes.add(code)) {
        return FailureResult(
          ValidationFailure(
            'Barcode $code is already used by another variant.',
          ),
        );
      }
      final barcodeConflict = await _findBarcodeConflict(
        organizationId,
        code,
        variant.id,
      );
      if (barcodeConflict != null) {
        return FailureResult(
          ValidationFailure(
            'Barcode $code is already used by SKU $barcodeConflict.',
          ),
        );
      }
    }

    final conflict = await _findSkuConflict(organizationId, skus, draft.id);
    if (conflict != null) {
      return FailureResult(ValidationFailure('SKU $conflict already exists.'));
    }

    try {
      final productId = draft.id ?? _uuid.v4();
      await _database.transaction(() async {
        if (draft.id == null) {
          await _database.into(_database.products).insert(
                ProductsCompanion.insert(
                  id: productId,
                  organizationId: organizationId,
                  name: name,
                  description: Value(draft.description?.trim()),
                  categoryId: Value(draft.categoryId),
                  brandId: Value(draft.brandId),
                  unitId: draft.unitId,
                  hasVariants: Value(draft.hasVariants),
                  isActive: Value(draft.isActive),
                ),
              );
        } else {
          await (_database.update(_database.products)
                ..where(
                  (t) =>
                      t.id.equals(productId) &
                      t.organizationId.equals(organizationId),
                ))
              .write(
            ProductsCompanion(
              name: Value(name),
              description: Value(draft.description?.trim()),
              categoryId: Value(draft.categoryId),
              brandId: Value(draft.brandId),
              unitId: Value(draft.unitId),
              hasVariants: Value(draft.hasVariants),
              isActive: Value(draft.isActive),
              updatedAt: Value(DateTime.now()),
              version: const Value.absent(),
            ),
          );
        }

        final keptIds = <String>{};
        for (final variant in draft.variants) {
          final variantId = variant.id ?? _uuid.v4();
          keptIds.add(variantId);
          final existingVariant = variant.id == null
              ? null
              : await (_database.select(_database.productVariants)
                    ..where(
                      (t) =>
                          t.id.equals(variant.id!) &
                          t.organizationId.equals(organizationId),
                    ))
                  .getSingleOrNull();
          if (existingVariant != null &&
              (existingVariant.costPriceMinor != variant.costPriceMinor ||
                  existingVariant.sellingPriceMinor !=
                      variant.sellingPriceMinor ||
                  existingVariant.wholesalePriceMinor !=
                      variant.wholesalePriceMinor)) {
            await _database.into(_database.productPriceChanges).insert(
                  ProductPriceChangesCompanion.insert(
                    id: _uuid.v4(),
                    organizationId: organizationId,
                    productVariantId: variantId,
                    oldCostMinor: existingVariant.costPriceMinor,
                    newCostMinor: variant.costPriceMinor,
                    oldSellingPriceMinor: existingVariant.sellingPriceMinor,
                    newSellingPriceMinor: variant.sellingPriceMinor,
                    oldWholesalePriceMinor:
                        Value(existingVariant.wholesalePriceMinor),
                    newWholesalePriceMinor: Value(variant.wholesalePriceMinor),
                    reason: 'Price updated',
                    changedBy: userId,
                  ),
                );
          }
          final companion = ProductVariantsCompanion.insert(
            id: variantId,
            organizationId: organizationId,
            productId: productId,
            name: Value(variant.name?.trim()),
            sku: variant.sku.trim().toUpperCase(),
            costPriceMinor: variant.costPriceMinor,
            sellingPriceMinor: variant.sellingPriceMinor,
            wholesalePriceMinor: Value(variant.wholesalePriceMinor),
            lowStockThreshold: Value(variant.lowStockThreshold),
            hasExpiry: Value(variant.hasExpiry),
            expiryDate: Value(
              variant.hasExpiry ? variant.expiryDate : null,
            ),
          );
          await _database
              .into(_database.productVariants)
              .insertOnConflictUpdate(companion);
          await _syncBarcode(organizationId, variantId, variant.barcode);
        }

        final existing = await (_database.select(_database.productVariants)
              ..where(
                (t) => t.productId.equals(productId) & t.deletedAt.isNull(),
              ))
            .get();
        for (final row in existing) {
          if (keptIds.contains(row.id)) continue;
          await (_database.update(_database.productVariants)
                ..where((t) => t.id.equals(row.id)))
              .write(
            ProductVariantsCompanion(deletedAt: Value(DateTime.now())),
          );
        }
      });
      return Success(productId);
    } on _BarcodeConflictException catch (error) {
      return FailureResult(
        ValidationFailure('Barcode is already used by SKU ${error.sku}.'),
      );
    } catch (error, stack) {
      AppLogger.error('Saving product failed', error: error, stackTrace: stack);
      return const FailureResult(
        DatabaseFailure('Could not save the product.'),
      );
    }
  }

  @override
  Stream<List<PriceChangeSummary>> watchPriceChanges({
    required String organizationId,
    required String variantId,
  }) {
    final query = _database.select(_database.productPriceChanges).join([
      innerJoin(
        _database.productVariants,
        _database.productVariants.id
            .equalsExp(_database.productPriceChanges.productVariantId),
      ),
      innerJoin(
        _database.users,
        _database.users.id.equalsExp(_database.productPriceChanges.changedBy),
      ),
    ])
      ..where(
        _database.productPriceChanges.organizationId.equals(organizationId) &
            _database.productPriceChanges.productVariantId.equals(variantId),
      )
      ..orderBy([
        OrderingTerm.desc(_database.productPriceChanges.changedAt),
      ]);
    return query.watch().map(
          (rows) => [
            for (final row in rows)
              PriceChangeSummary(
                id: row.readTable(_database.productPriceChanges).id,
                variantId: variantId,
                variantName:
                    row.readTable(_database.productVariants).name ?? '',
                sku: row.readTable(_database.productVariants).sku,
                oldCostMinor:
                    row.readTable(_database.productPriceChanges).oldCostMinor,
                newCostMinor:
                    row.readTable(_database.productPriceChanges).newCostMinor,
                oldSellingPriceMinor: row
                    .readTable(_database.productPriceChanges)
                    .oldSellingPriceMinor,
                newSellingPriceMinor: row
                    .readTable(_database.productPriceChanges)
                    .newSellingPriceMinor,
                reason: row.readTable(_database.productPriceChanges).reason,
                changedByName: row.readTable(_database.users).displayName,
                changedAt:
                    row.readTable(_database.productPriceChanges).changedAt,
              ),
          ],
        );
  }

  Future<String?> _findSkuConflict(
    String organizationId,
    List<String> skus,
    String? productId,
  ) async {
    final rows = await (_database.select(_database.productVariants)
          ..where(
            (t) =>
                t.organizationId.equals(organizationId) &
                t.sku.isIn(skus) &
                t.deletedAt.isNull(),
          ))
        .get();
    for (final row in rows) {
      if (productId == null || row.productId != productId) return row.sku;
    }
    return null;
  }

  Future<String?> _findBarcodeConflict(
    String organizationId,
    String code,
    String? variantId,
  ) async {
    final query = _database.select(_database.barcodes).join([
      innerJoin(
        _database.productVariants,
        _database.productVariants.id
            .equalsExp(_database.barcodes.productVariantId),
      ),
    ])
      ..where(
        _database.barcodes.organizationId.equals(organizationId) &
            _database.barcodes.code.equals(code) &
            _database.barcodes.deletedAt.isNull(),
      )
      ..limit(1);
    final row = await query.getSingleOrNull();
    if (row == null) return null;
    final variant = row.readTable(_database.productVariants);
    return variant.id == variantId ? null : variant.sku;
  }

  Future<void> _syncBarcode(
    String organizationId,
    String variantId,
    String? barcode,
  ) async {
    final code = barcode?.trim() ?? '';
    if (code.isNotEmpty) {
      final conflict =
          await _findBarcodeConflict(organizationId, code, variantId);
      if (conflict != null) throw _BarcodeConflictException(conflict);
    }
    final existing = await (_database.select(_database.barcodes)
          ..where(
            (t) => t.productVariantId.equals(variantId) & t.deletedAt.isNull(),
          ))
        .getSingleOrNull();
    if (code.isEmpty) {
      if (existing != null) {
        await (_database.update(_database.barcodes)
              ..where((t) => t.id.equals(existing.id)))
            .write(BarcodesCompanion(deletedAt: Value(DateTime.now())));
      }
      return;
    }
    if (existing == null) {
      await _database.into(_database.barcodes).insert(
            BarcodesCompanion.insert(
              id: _uuid.v4(),
              organizationId: organizationId,
              productVariantId: variantId,
              code: code,
            ),
          );
    } else if (existing.code != code) {
      await (_database.update(_database.barcodes)
            ..where((t) => t.id.equals(existing.id)))
          .write(BarcodesCompanion(code: Value(code)));
    }
  }

  @override
  Future<Result<void>> archiveProduct(
    String organizationId,
    String productId,
  ) async {
    try {
      await _database.transaction(() async {
        final now = DateTime.now();
        await (_database.update(_database.products)
              ..where(
                (t) =>
                    t.id.equals(productId) &
                    t.organizationId.equals(organizationId),
              ))
            .write(
          ProductsCompanion(
            deletedAt: Value(now),
            isActive: const Value(false),
          ),
        );
        await (_database.update(_database.productVariants)
              ..where((t) => t.productId.equals(productId)))
            .write(ProductVariantsCompanion(deletedAt: Value(now)));
      });
      return const Success(null);
    } catch (error, stack) {
      AppLogger.error(
        'Archiving product failed',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(
        DatabaseFailure('Could not archive the product.'),
      );
    }
  }

  @override
  Stream<List<LookupItem>> watchCategories(String organizationId) => (_database
          .select(_database.categories)
        ..where(
          (t) => t.organizationId.equals(organizationId) & t.deletedAt.isNull(),
        )
        ..orderBy([(t) => OrderingTerm.asc(t.name)]))
      .watch()
      .map(
        (rows) =>
            rows.map((row) => LookupItem(id: row.id, name: row.name)).toList(),
      );

  @override
  Stream<List<LookupItem>> watchBrands(String organizationId) => (_database
          .select(_database.brands)
        ..where(
          (t) => t.organizationId.equals(organizationId) & t.deletedAt.isNull(),
        )
        ..orderBy([(t) => OrderingTerm.asc(t.name)]))
      .watch()
      .map(
        (rows) =>
            rows.map((row) => LookupItem(id: row.id, name: row.name)).toList(),
      );

  @override
  Stream<List<LookupItem>> watchUnits(String organizationId) => (_database
          .select(_database.units)
        ..where(
          (t) => t.organizationId.equals(organizationId) & t.deletedAt.isNull(),
        )
        ..orderBy([(t) => OrderingTerm.asc(t.name)]))
      .watch()
      .map(
        (rows) => rows
            .map(
              (row) => LookupItem(
                id: row.id,
                name: row.name,
                symbol: row.symbol,
              ),
            )
            .toList(),
      );

  @override
  Future<Result<String>> saveCategory(
    String organizationId,
    String name, {
    String? id,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      return const FailureResult(
        ValidationFailure('Category name is required.'),
      );
    }
    final categoryId = id ?? _uuid.v4();
    await _database.into(_database.categories).insertOnConflictUpdate(
          CategoriesCompanion.insert(
            id: categoryId,
            organizationId: organizationId,
            name: trimmed,
          ),
        );
    return Success(categoryId);
  }

  @override
  Future<Result<String>> saveBrand(
    String organizationId,
    String name, {
    String? id,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      return const FailureResult(ValidationFailure('Brand name is required.'));
    }
    final brandId = id ?? _uuid.v4();
    await _database.into(_database.brands).insertOnConflictUpdate(
          BrandsCompanion.insert(
            id: brandId,
            organizationId: organizationId,
            name: trimmed,
          ),
        );
    return Success(brandId);
  }

  @override
  Future<Result<String>> saveUnit(
    String organizationId,
    String name,
    String symbol, {
    String? id,
  }) async {
    final trimmedName = name.trim();
    final trimmedSymbol = symbol.trim();
    if (trimmedName.isEmpty || trimmedSymbol.isEmpty) {
      return const FailureResult(
        ValidationFailure('Unit name and symbol are required.'),
      );
    }
    final unitId = id ?? _uuid.v4();
    await _database.into(_database.units).insertOnConflictUpdate(
          UnitsCompanion.insert(
            id: unitId,
            organizationId: organizationId,
            name: trimmedName,
            symbol: trimmedSymbol,
          ),
        );
    return Success(unitId);
  }

  @override
  Future<Result<void>> deleteCategory({
    required String organizationId,
    required String userId,
    required String categoryId,
  }) =>
      _setLookupDeleted(
        organizationId: organizationId,
        userId: userId,
        kind: _LookupKind.category,
        id: categoryId,
        deleted: true,
      );

  @override
  Future<Result<void>> restoreCategory({
    required String organizationId,
    required String userId,
    required String categoryId,
  }) =>
      _setLookupDeleted(
        organizationId: organizationId,
        userId: userId,
        kind: _LookupKind.category,
        id: categoryId,
        deleted: false,
      );

  @override
  Future<Result<void>> deleteBrand({
    required String organizationId,
    required String userId,
    required String brandId,
  }) =>
      _setLookupDeleted(
        organizationId: organizationId,
        userId: userId,
        kind: _LookupKind.brand,
        id: brandId,
        deleted: true,
      );

  @override
  Future<Result<void>> restoreBrand({
    required String organizationId,
    required String userId,
    required String brandId,
  }) =>
      _setLookupDeleted(
        organizationId: organizationId,
        userId: userId,
        kind: _LookupKind.brand,
        id: brandId,
        deleted: false,
      );

  @override
  Future<Result<void>> deleteUnit({
    required String organizationId,
    required String userId,
    required String unitId,
  }) =>
      _setLookupDeleted(
        organizationId: organizationId,
        userId: userId,
        kind: _LookupKind.unit,
        id: unitId,
        deleted: true,
      );

  @override
  Future<Result<void>> restoreUnit({
    required String organizationId,
    required String userId,
    required String unitId,
  }) =>
      _setLookupDeleted(
        organizationId: organizationId,
        userId: userId,
        kind: _LookupKind.unit,
        id: unitId,
        deleted: false,
      );

  Future<Result<void>> _setLookupDeleted({
    required String organizationId,
    required String userId,
    required _LookupKind kind,
    required String id,
    required bool deleted,
  }) async {
    try {
      final allowed = await PermissionCheck(_database).has(
        userId: userId,
        organizationId: organizationId,
        permissionCode: ZxPermission.deleteProducts.code,
      );
      if (!allowed) {
        return const FailureResult(
          PermissionFailure('You are not allowed to delete catalog records.'),
        );
      }
      final deviceId = await DeviceIdentityService(_database).getOrCreate();
      final now = DateTime.now();
      final changed = await _database.transaction<bool>(() async {
        switch (kind) {
          case _LookupKind.category:
            final current = await (_database.select(_database.categories)
                  ..where(
                    (t) =>
                        t.id.equals(id) &
                        t.organizationId.equals(organizationId),
                  ))
                .getSingleOrNull();
            if (current == null) return false;
            await (_database.update(_database.categories)
                  ..where((t) => t.id.equals(id)))
                .write(
              CategoriesCompanion(
                deletedAt: Value(deleted ? now : null),
                updatedAt: Value(now),
              ),
            );
          case _LookupKind.brand:
            final current = await (_database.select(_database.brands)
                  ..where(
                    (t) =>
                        t.id.equals(id) &
                        t.organizationId.equals(organizationId),
                  ))
                .getSingleOrNull();
            if (current == null) return false;
            await (_database.update(_database.brands)
                  ..where((t) => t.id.equals(id)))
                .write(
              BrandsCompanion(
                deletedAt: Value(deleted ? now : null),
                updatedAt: Value(now),
              ),
            );
          case _LookupKind.unit:
            final current = await (_database.select(_database.units)
                  ..where(
                    (t) =>
                        t.id.equals(id) &
                        t.organizationId.equals(organizationId),
                  ))
                .getSingleOrNull();
            if (current == null) return false;
            await (_database.update(_database.units)
                  ..where((t) => t.id.equals(id)))
                .write(
              UnitsCompanion(
                deletedAt: Value(deleted ? now : null),
                updatedAt: Value(now),
              ),
            );
        }
        final entityType = kind.name;
        await AuditEventWriter(_database).record(
          organizationId: organizationId,
          branchId: null,
          actorUserId: userId,
          action: deleted
              ? '${entityType.toUpperCase()}_DELETED'
              : '${entityType.toUpperCase()}_RESTORED',
          entityType: entityType,
          entityId: id,
          occurredAt: now,
          details: {'deleted': deleted},
        );
        await SyncOutboxWriter(SyncOutboxRepositoryImpl(_database)).enqueue(
          organizationId: organizationId,
          entityType: entityType,
          entityId: id,
          operation: deleted ? SyncOperation.delete : SyncOperation.upsert,
          payload: {
            'id': id,
            'deleted': deleted,
            'updated_at': now.toIso8601String(),
          },
          baseVersion: 0,
          localVersion: 1,
          deviceId: deviceId,
          userId: userId,
        );
        return true;
      });
      if (!changed) {
        return const FailureResult(NotFoundFailure('Record not found.'));
      }
      return const Success(null);
    } catch (error, stack) {
      AppLogger.error(
        'Catalog lookup mutation failed',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(
        DatabaseFailure('Could not update the catalog record.'),
      );
    }
  }

  @override
  Future<void> ensureDefaultUnits(String organizationId) async {
    final existing = await (_database.select(_database.units)
          ..where((t) => t.organizationId.equals(organizationId)))
        .get();
    if (existing.isNotEmpty) return;
    const defaults = {
      'Piece': 'pcs',
      'Box': 'box',
      'Kilogram': 'kg',
      'Litre': 'L',
    };
    await _database.batch((batch) {
      batch.insertAll(
        _database.units,
        [
          for (final entry in defaults.entries)
            UnitsCompanion.insert(
              id: _uuid.v4(),
              organizationId: organizationId,
              name: entry.key,
              symbol: entry.value,
            ),
        ],
      );
    });
  }

  @override
  Future<String> generateSku(String organizationId, String productName) async {
    final letters = productName
        .toUpperCase()
        .replaceAll(RegExp('[^A-Z0-9 ]'), '')
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .map((part) => part.substring(0, part.length >= 3 ? 3 : part.length))
        .take(2)
        .join();
    final prefix = letters.isEmpty ? 'SKU' : letters;
    final count = await (_database.select(_database.productVariants)
          ..where((t) => t.organizationId.equals(organizationId)))
        .get();
    var sequence = count.length + 1;
    while (true) {
      final candidate = '$prefix-${sequence.toString().padLeft(4, '0')}';
      final clash = await (_database.select(_database.productVariants)
            ..where(
              (t) =>
                  t.organizationId.equals(organizationId) &
                  t.sku.equals(candidate) &
                  t.deletedAt.isNull(),
            ))
          .getSingleOrNull();
      if (clash == null) return candidate;
      sequence++;
    }
  }

  ProductVariantDetail _mapVariant(ProductVariantRow row, String? barcode) =>
      ProductVariantDetail(
        id: row.id,
        productId: row.productId,
        name: row.name,
        sku: row.sku,
        costPriceMinor: row.costPriceMinor,
        sellingPriceMinor: row.sellingPriceMinor,
        wholesalePriceMinor: row.wholesalePriceMinor,
        lowStockThreshold: row.lowStockThreshold,
        isActive: row.isActive,
        barcode: barcode,
        hasExpiry: row.hasExpiry,
        expiryDate: row.expiryDate,
      );
}
