@Tags(['database'])
library;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zaymax/core/database/app_database.dart';
import 'package:zaymax/core/utils/result.dart';
import 'package:zaymax/features/products/data/product_repository_impl.dart';
import 'package:zaymax/features/products/domain/entities/catalog_entities.dart';

void main() {
  late AppDatabase database;
  late ProductRepositoryImpl products;

  const organizationId = 'org-1';
  const userId = 'user-1';

  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    products = ProductRepositoryImpl(database);
    await database.into(database.users).insert(
          UsersCompanion.insert(
            id: userId,
            username: 'owner',
            displayName: 'Owner',
            passwordHash: 'x',
          ),
        );
    await database.into(database.organizations).insert(
          OrganizationsCompanion.insert(
            id: organizationId,
            name: 'Shop',
            ownerUserId: userId,
          ),
        );
    await database.into(database.units).insert(
          UnitsCompanion.insert(
            id: 'unit-1',
            organizationId: organizationId,
            name: 'Piece',
            symbol: 'pcs',
          ),
        );
  });

  tearDown(() => database.close());

  test('rejects a barcode already assigned to another SKU', () async {
    final first = await products.saveProduct(
      organizationId: organizationId,
      userId: userId,
      draft: const ProductDraft(
        name: 'First item',
        unitId: 'unit-1',
        variants: [
          VariantDraft(
            sku: 'SKU-1',
            costPriceMinor: 100,
            sellingPriceMinor: 200,
            barcode: '123456',
          ),
        ],
      ),
    );
    expect(first, isA<Success<String>>());

    final duplicate = await products.saveProduct(
      organizationId: organizationId,
      userId: userId,
      draft: const ProductDraft(
        name: 'Second item',
        unitId: 'unit-1',
        variants: [
          VariantDraft(
            sku: 'SKU-2',
            costPriceMinor: 100,
            sellingPriceMinor: 200,
            barcode: '123456',
          ),
        ],
      ),
    );
    expect(duplicate, isA<FailureResult<String>>());
    final failure = (duplicate as FailureResult<String>).failure;
    expect(
      failure.message,
      contains('Barcode 123456 is already used by SKU SKU-1.'),
    );
    expect(await database.select(database.products).get(), hasLength(1));
  });

  test('database has a partial unique index for active organization barcodes',
      () async {
    final index = await database
        .customSelect(
          "SELECT sql FROM sqlite_master WHERE type = 'index' "
          "AND name = 'idx_barcodes_active_org_code'",
        )
        .getSingle();
    expect(
      index.read<String>('sql'),
      contains('UNIQUE INDEX idx_barcodes_active_org_code'),
    );
    expect(index.read<String>('sql'), contains('WHERE deleted_at IS NULL'));
  });
}
