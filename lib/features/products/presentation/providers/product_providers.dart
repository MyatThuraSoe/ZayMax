import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/undo/undo_service.dart';
import '../../../../core/utils/result.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../data/product_repository_impl.dart';
import '../../domain/entities/catalog_entities.dart';
import '../../domain/repositories/product_repository.dart';

final productRepositoryProvider = Provider<ProductRepository>((ref) {
  return ProductRepositoryImpl(ref.watch(appDatabaseProvider));
});

final activeOrganizationIdProvider = Provider<String?>((ref) {
  return ref.watch(sessionControllerProvider).business?.id;
});

@immutable
class ProductFilter {
  const ProductFilter({
    this.query = '',
    this.categoryId,
    this.activeOnly = false,
  });

  final String query;
  final String? categoryId;
  final bool activeOnly;

  ProductFilter copyWith({
    String? query,
    String? categoryId,
    bool clearCategory = false,
    bool? activeOnly,
  }) =>
      ProductFilter(
        query: query ?? this.query,
        categoryId: clearCategory ? null : categoryId ?? this.categoryId,
        activeOnly: activeOnly ?? this.activeOnly,
      );
}

final productFilterProvider =
    NotifierProvider<ProductFilterController, ProductFilter>(
  ProductFilterController.new,
);

class ProductFilterController extends Notifier<ProductFilter> {
  @override
  ProductFilter build() => const ProductFilter();

  void setQuery(String query) => state = state.copyWith(query: query);
  void setCategory(String? categoryId) => state = categoryId == null
      ? state.copyWith(clearCategory: true)
      : state.copyWith(categoryId: categoryId);
  void toggleActiveOnly() =>
      state = state.copyWith(activeOnly: !state.activeOnly);
}

final productListProvider = StreamProvider<List<ProductDetail>>((ref) {
  final organizationId = ref.watch(activeOrganizationIdProvider);
  if (organizationId == null) return Stream.value(const []);
  final filter = ref.watch(productFilterProvider);
  return ref.watch(productRepositoryProvider).watchProducts(
        organizationId: organizationId,
        query: filter.query,
        categoryId: filter.categoryId,
        activeOnly: filter.activeOnly,
      );
});

final categoriesProvider = StreamProvider<List<LookupItem>>((ref) {
  final organizationId = ref.watch(activeOrganizationIdProvider);
  if (organizationId == null) return Stream.value(const []);
  final hidden = ref.watch(undoControllerProvider);
  return ref
      .watch(productRepositoryProvider)
      .watchCategories(organizationId)
      .map(
        (items) => items
            .where((item) => !hidden.contains('category:${item.id}'))
            .toList(),
      );
});

final brandsProvider = StreamProvider<List<LookupItem>>((ref) {
  final organizationId = ref.watch(activeOrganizationIdProvider);
  if (organizationId == null) return Stream.value(const []);
  final hidden = ref.watch(undoControllerProvider);
  return ref.watch(productRepositoryProvider).watchBrands(organizationId).map(
        (items) => items
            .where((item) => !hidden.contains('brand:${item.id}'))
            .toList(),
      );
});

final unitsProvider = StreamProvider<List<LookupItem>>((ref) {
  final organizationId = ref.watch(activeOrganizationIdProvider);
  if (organizationId == null) return Stream.value(const []);
  final hidden = ref.watch(undoControllerProvider);
  return ref.watch(productRepositoryProvider).watchUnits(organizationId).map(
        (items) =>
            items.where((item) => !hidden.contains('unit:${item.id}')).toList(),
      );
});

/// Product 360 data for the owning product of [variantId].
final productByVariantIdProvider =
    FutureProvider.family<ProductDetail?, String>((ref, variantId) {
  final organizationId = ref.watch(activeOrganizationIdProvider);
  if (organizationId == null) return Future.value(null);
  return ref
      .watch(productRepositoryProvider)
      .productByVariantId(organizationId, variantId);
});

final priceHistoryProvider =
    StreamProvider.family<List<PriceChangeSummary>, String>((ref, variantId) {
  final organizationId = ref.watch(activeOrganizationIdProvider);
  if (organizationId == null) return Stream.value(const []);
  return ref.watch(productRepositoryProvider).watchPriceChanges(
        organizationId: organizationId,
        variantId: variantId,
      );
});

/// Application-layer guard: permissions are enforced here, not only in the UI.
class ProductActions {
  ProductActions(this._ref);
  final Ref _ref;

  ProductRepository get _repository => _ref.read(productRepositoryProvider);
  String? get _organizationId => _ref.read(activeOrganizationIdProvider);

  Result<String> _guard(ZxPermission permission) {
    final session = _ref.read(sessionControllerProvider);
    if (_organizationId == null) {
      return const FailureResult(
        PermissionFailure('Select a business before changing the catalog.'),
      );
    }
    if (!session.can(permission.code)) {
      return FailureResult(
        PermissionFailure(
          'You are not allowed to ${permission.label.toLowerCase()}.',
        ),
      );
    }
    return Success(_organizationId!);
  }

  Future<Result<String>> saveProduct(ProductDraft draft) async {
    final guard = _guard(
      draft.id == null
          ? ZxPermission.createProducts
          : ZxPermission.editProducts,
    );
    final session = _ref.read(sessionControllerProvider);
    final userId = session.user?.id;
    if (userId == null) {
      return const FailureResult(
        PermissionFailure('Sign in before changing the catalog.'),
      );
    }
    return guard.fold(
      FailureResult.new,
      (organizationId) => _repository.saveProduct(
        organizationId: organizationId,
        userId: userId,
        draft: draft,
      ),
    );
  }

  Future<Result<void>> archiveProduct(String productId) async {
    final guard = _guard(ZxPermission.deleteProducts);
    return guard.fold(
      FailureResult.new,
      (organizationId) => _repository.archiveProduct(organizationId, productId),
    );
  }

  Future<Result<String>> saveCategory(String name, {String? id}) async {
    final guard = _guard(ZxPermission.createProducts);
    return guard.fold(
      FailureResult.new,
      (organizationId) =>
          _repository.saveCategory(organizationId, name, id: id),
    );
  }

  Future<Result<String>> saveBrand(String name, {String? id}) async {
    final guard = _guard(ZxPermission.createProducts);
    return guard.fold(
      FailureResult.new,
      (organizationId) => _repository.saveBrand(organizationId, name, id: id),
    );
  }

  Future<Result<String>> saveUnit(
    String name,
    String symbol, {
    String? id,
  }) async {
    final guard = _guard(ZxPermission.createProducts);
    return guard.fold(
      FailureResult.new,
      (organizationId) =>
          _repository.saveUnit(organizationId, name, symbol, id: id),
    );
  }

  Future<Result<void>> deleteCategory(String categoryId) => _lookupMutation(
        (organizationId, userId) => _repository.deleteCategory(
          organizationId: organizationId,
          userId: userId,
          categoryId: categoryId,
        ),
      );

  Future<Result<void>> restoreCategory(String categoryId) => _lookupMutation(
        (organizationId, userId) => _repository.restoreCategory(
          organizationId: organizationId,
          userId: userId,
          categoryId: categoryId,
        ),
      );

  Future<Result<void>> deleteBrand(String brandId) => _lookupMutation(
        (organizationId, userId) => _repository.deleteBrand(
          organizationId: organizationId,
          userId: userId,
          brandId: brandId,
        ),
      );

  Future<Result<void>> restoreBrand(String brandId) => _lookupMutation(
        (organizationId, userId) => _repository.restoreBrand(
          organizationId: organizationId,
          userId: userId,
          brandId: brandId,
        ),
      );

  Future<Result<void>> deleteUnit(String unitId) => _lookupMutation(
        (organizationId, userId) => _repository.deleteUnit(
          organizationId: organizationId,
          userId: userId,
          unitId: unitId,
        ),
      );

  Future<Result<void>> restoreUnit(String unitId) => _lookupMutation(
        (organizationId, userId) => _repository.restoreUnit(
          organizationId: organizationId,
          userId: userId,
          unitId: unitId,
        ),
      );

  Future<Result<void>> _lookupMutation(
    Future<Result<void>> Function(String organizationId, String userId)
        operation,
  ) {
    final guard = _guard(ZxPermission.deleteProducts);
    final userId = _ref.read(sessionControllerProvider).user?.id;
    if (userId == null) {
      return Future.value(
        const FailureResult(
          PermissionFailure('Sign in before changing the catalog.'),
        ),
      );
    }
    return guard.fold(
      (failure) => Future<Result<void>>.value(FailureResult(failure)),
      (organizationId) => operation(organizationId, userId),
    );
  }

  Future<String> suggestSku(String productName) async {
    final organizationId = _organizationId;
    if (organizationId == null) return '';
    return _repository.generateSku(organizationId, productName);
  }

  Future<void> ensureDefaultUnits() async {
    final organizationId = _organizationId;
    if (organizationId == null) return;
    await _repository.ensureDefaultUnits(organizationId);
  }
}

final productActionsProvider = Provider(ProductActions.new);
