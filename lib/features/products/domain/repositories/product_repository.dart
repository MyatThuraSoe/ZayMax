import '../../../../core/utils/result.dart';
import '../entities/catalog_entities.dart';

abstract interface class ProductRepository {
  Stream<List<ProductDetail>> watchProducts({
    required String organizationId,
    String query = '',
    String? categoryId,
    bool activeOnly = false,
  });

  Future<ProductDetail?> productById(String organizationId, String id);

  /// Resolves the product that owns [variantId], for the Product 360 page.
  Future<ProductDetail?> productByVariantId(
    String organizationId,
    String variantId,
  );
  Future<ProductVariantDetail?> variantByBarcode(
    String organizationId,
    String barcode,
  );
  Future<Result<String>> saveProduct({
    required String organizationId,
    required String userId,
    required ProductDraft draft,
  });
  Future<Result<void>> archiveProduct(String organizationId, String productId);

  Stream<List<LookupItem>> watchCategories(String organizationId);
  Stream<List<LookupItem>> watchBrands(String organizationId);
  Stream<List<LookupItem>> watchUnits(String organizationId);
  Future<Result<String>> saveCategory(
    String organizationId,
    String name, {
    String? id,
  });
  Future<Result<String>> saveBrand(
    String organizationId,
    String name, {
    String? id,
  });
  Future<Result<String>> saveUnit(
    String organizationId,
    String name,
    String symbol, {
    String? id,
  });
  Future<Result<void>> deleteCategory({
    required String organizationId,
    required String userId,
    required String categoryId,
  });
  Future<Result<void>> restoreCategory({
    required String organizationId,
    required String userId,
    required String categoryId,
  });
  Future<Result<void>> deleteBrand({
    required String organizationId,
    required String userId,
    required String brandId,
  });
  Future<Result<void>> restoreBrand({
    required String organizationId,
    required String userId,
    required String brandId,
  });
  Future<Result<void>> deleteUnit({
    required String organizationId,
    required String userId,
    required String unitId,
  });
  Future<Result<void>> restoreUnit({
    required String organizationId,
    required String userId,
    required String unitId,
  });
  Future<void> ensureDefaultUnits(String organizationId);
  Future<String> generateSku(String organizationId, String productName);
  Stream<List<PriceChangeSummary>> watchPriceChanges({
    required String organizationId,
    required String variantId,
  });
}
