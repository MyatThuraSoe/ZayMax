import 'package:drift/drift.dart';

import 'identity_tables.dart';

@DataClassName('CategoryRow')
class Categories extends Table {
  TextColumn get id => text()();
  TextColumn get organizationId => text().references(Organizations, #id)();
  TextColumn get name => text()();
  TextColumn get description => text().nullable()();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('BrandRow')
class Brands extends Table {
  TextColumn get id => text()();
  TextColumn get organizationId => text().references(Organizations, #id)();
  TextColumn get name => text()();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('UnitRow')
class Units extends Table {
  TextColumn get id => text()();
  TextColumn get organizationId => text().references(Organizations, #id)();
  TextColumn get name => text()();
  TextColumn get symbol => text()();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('ProductRow')
class Products extends Table {
  TextColumn get id => text()();
  TextColumn get organizationId => text().references(Organizations, #id)();
  TextColumn get name => text()();
  TextColumn get description => text().nullable()();
  TextColumn get categoryId => text().nullable().references(Categories, #id)();
  TextColumn get brandId => text().nullable().references(Brands, #id)();
  TextColumn get unitId => text().references(Units, #id)();
  BoolColumn get hasVariants => boolean().withDefault(const Constant(false))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  TextColumn get imagePath => text().nullable()();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  IntColumn get version => integer().withDefault(const Constant(1))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('ProductVariantRow')
class ProductVariants extends Table {
  TextColumn get id => text()();
  TextColumn get organizationId => text().references(Organizations, #id)();
  TextColumn get productId => text().references(Products, #id)();
  TextColumn get name => text().nullable()();
  TextColumn get sku => text()();
  // Drift's check() pattern references the generated column on the table
  // instance, which the analyzer mistakes for a recursive getter.
  IntColumn get costPriceMinor =>
      // ignore: recursive_getters
      integer().check(costPriceMinor.isBiggerOrEqualValue(0))();
  IntColumn get sellingPriceMinor =>
      // ignore: recursive_getters
      integer().check(sellingPriceMinor.isBiggerOrEqualValue(0))();
  IntColumn get wholesalePriceMinor => integer().nullable()();
  IntColumn get lowStockThreshold => integer().withDefault(const Constant(5))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  BoolColumn get hasExpiry => boolean().withDefault(const Constant(false))();
  DateTimeColumn get expiryDate => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  IntColumn get version => integer().withDefault(const Constant(1))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('BarcodeRow')
class Barcodes extends Table {
  TextColumn get id => text()();
  TextColumn get organizationId => text().references(Organizations, #id)();
  TextColumn get productVariantId => text().references(ProductVariants, #id)();
  TextColumn get code => text()();
  TextColumn get format => text().withDefault(const Constant('CODE128'))();
  BoolColumn get isPrimary => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('ProductPriceChangeRow')
class ProductPriceChanges extends Table {
  TextColumn get id => text()();
  TextColumn get organizationId => text().references(Organizations, #id)();
  TextColumn get productVariantId => text().references(ProductVariants, #id)();
  IntColumn get oldCostMinor => integer()();
  IntColumn get newCostMinor => integer()();
  IntColumn get oldSellingPriceMinor => integer()();
  IntColumn get newSellingPriceMinor => integer()();
  IntColumn get oldWholesalePriceMinor => integer().nullable()();
  IntColumn get newWholesalePriceMinor => integer().nullable()();
  TextColumn get reason => text()();
  TextColumn get changedBy => text().references(Users, #id)();
  DateTimeColumn get changedAt => dateTime().clientDefault(DateTime.now)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('PriceHistoryRow')
class PriceHistories extends Table {
  TextColumn get id => text()();
  TextColumn get organizationId => text().references(Organizations, #id)();
  TextColumn get variantId => text().references(ProductVariants, #id)();
  TextColumn get field => text()(); // selling | cost | wholesale
  IntColumn get oldMinor => integer()();
  IntColumn get newMinor => integer()();
  TextColumn get changedBy => text().references(Users, #id)();
  DateTimeColumn get changedAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  IntColumn get version => integer().withDefault(const Constant(1))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('PromotionRow')
class Promotions extends Table {
  TextColumn get id => text()();
  TextColumn get organizationId => text().references(Organizations, #id)();
  TextColumn get name => text()();
  TextColumn get type => text()(); // percentage_off | fixed_off_per_unit
  TextColumn get scope => text()(); // all | product | category
  TextColumn get scopeId => text().nullable()(); // productId or categoryId
  DateTimeColumn get startsAt => dateTime()();
  DateTimeColumn get endsAt => dateTime()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  IntColumn get priority => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  IntColumn get version => integer().withDefault(const Constant(1))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('PromotionTierRow')
class PromotionTiers extends Table {
  TextColumn get id => text()();
  TextColumn get promotionId => text().references(Promotions, #id)();
  IntColumn get minQty => integer()();
  IntColumn get value => integer()(); // bp for percentage, minor for fixed
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('PriceListRow')
class PriceLists extends Table {
  TextColumn get id => text()();
  TextColumn get organizationId => text().references(Organizations, #id)();
  TextColumn get name => text()();
  BoolColumn get isActive => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  IntColumn get version => integer().withDefault(const Constant(1))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('PriceListItemRow')
class PriceListItems extends Table {
  TextColumn get id => text()();
  TextColumn get organizationId => text().references(Organizations, #id)();
  TextColumn get priceListId => text().references(PriceLists, #id)();
  TextColumn get variantId => text().references(ProductVariants, #id)();
  IntColumn get priceMinor =>
      // ignore: recursive_getters
      integer().check(priceMinor.isBiggerOrEqualValue(0))();
  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
        {priceListId, variantId},
      ];
}
