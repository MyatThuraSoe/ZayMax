import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/sync/providers/sync_providers.dart';
import '../../../../core/utils/result.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../pricing/presentation/providers/price_list_providers.dart';
import '../../../promotions/domain/entities/promotion_entities.dart';
import '../../../promotions/domain/services/promotion_rules.dart';
import '../../../promotions/presentation/providers/promotion_providers.dart';
import '../../../settings/domain/entities/shop_info_entities.dart';
import '../../../settings/presentation/providers/shop_info_providers.dart';
import '../../data/held_cart_store.dart';
import '../../data/sales_repository_impl.dart';
import '../../domain/entities/sales_entities.dart';
import '../../domain/repositories/sales_repository.dart';
import '../../domain/services/sale_rules.dart';

final salesRepositoryProvider = Provider<SalesRepository>((ref) {
  return SalesRepositoryImpl(ref.watch(appDatabaseProvider));
});

final posSearchProvider = NotifierProvider<PosSearchController, String>(
  PosSearchController.new,
);

class PosSearchController extends Notifier<String> {
  @override
  String build() => '';

  void setQuery(String value) => state = value;
  void clear() => state = '';
}

final debouncedPosSearchProvider = StreamProvider.autoDispose<String>((ref) {
  final controller = StreamController<String>();
  Timer? timer;
  controller.add(ref.read(posSearchProvider));
  ref.listen(posSearchProvider, (_, query) {
    timer?.cancel();
    timer = Timer(const Duration(milliseconds: 250), () {
      if (!controller.isClosed) controller.add(query);
    });
  });
  ref.onDispose(() {
    timer?.cancel();
    controller.close();
  });
  return controller.stream;
});

final activePriceListIdProvider = Provider<String?>((ref) {
  final lists = ref.watch(priceListsProvider).value ?? const [];
  for (final list in lists) {
    if (list.isActive) return list.id;
  }
  return null;
});

final posPriceListSelectionProvider =
    NotifierProvider<PosPriceListSelectionController, String?>(
  PosPriceListSelectionController.new,
);

/// User-selected POS price list; null means "follow the active list".
class PosPriceListSelectionController extends Notifier<String?> {
  @override
  String? build() {
    ref.watch(sessionControllerProvider);
    return null;
  }

  void select(String? priceListId) => state = priceListId;
  void reset() => state = null;
}

final effectivePosPriceListIdProvider = Provider<String?>((ref) {
  return ref.watch(posPriceListSelectionProvider) ??
      ref.watch(activePriceListIdProvider);
});

final posPriceListPricesProvider = Provider<Map<String, int>>((ref) {
  final organizationId = ref.watch(sessionControllerProvider).business?.id;
  final priceListId = ref.watch(effectivePosPriceListIdProvider);
  if (organizationId == null || priceListId == null) return const {};
  return ref
          .watch(
            priceListPricesProvider(
              (organizationId: organizationId, priceListId: priceListId),
            ),
          )
          .value ??
      const {};
});

final posPromotionsProvider = Provider<List<Promotion>>((ref) {
  return ref.watch(promotionsProvider).value ?? const [];
});

final posProductsProvider = StreamProvider<List<PosProduct>>((ref) {
  final session = ref.watch(sessionControllerProvider);
  final organizationId = session.business?.id;
  final branchId = session.branch?.id;
  if (organizationId == null || branchId == null) {
    return Stream.value(const []);
  }
  final prices = ref.watch(posPriceListPricesProvider);
  return ref
      .watch(salesRepositoryProvider)
      .watchPosProducts(
        organizationId: organizationId,
        branchId: branchId,
        query: ref.watch(debouncedPosSearchProvider).value ?? '',
      )
      .map(
        (rows) => [
          for (final product in rows)
            product.withUnitPrice(
              prices[product.variantId] ?? product.basePriceMinor,
            ),
        ],
      );
});

@immutable
class PosCartState {
  const PosCartState({
    required this.checkoutKey,
    this.lines = const [],
    this.customer,
    this.discount,
    this.note,
    this.priceListId,
  });

  final String checkoutKey;
  final List<PosCartLine> lines;
  final CustomerSummary? customer;
  final SaleDiscountDraft? discount;
  final String? note;
  final String? priceListId;

  int get subtotalMinor => lines.fold(
        0,
        (total, line) => total + line.lineTotalMinor,
      );

  int get discountMinor => SaleRules.discountAmount(
        subtotalMinor: subtotalMinor,
        discount: discount,
      );

  int get totalMinor => SaleRules.total(
        subtotalMinor: subtotalMinor,
        discountMinor: discountMinor,
      );

  PosCartState copyWith({
    String? checkoutKey,
    List<PosCartLine>? lines,
    CustomerSummary? customer,
    bool clearCustomer = false,
    SaleDiscountDraft? discount,
    bool clearDiscount = false,
    String? note,
    String? priceListId,
    bool clearPriceList = false,
  }) =>
      PosCartState(
        checkoutKey: checkoutKey ?? this.checkoutKey,
        lines: lines ?? this.lines,
        customer: clearCustomer ? null : customer ?? this.customer,
        discount: clearDiscount ? null : discount ?? this.discount,
        note: note ?? this.note,
        priceListId: clearPriceList ? null : priceListId ?? this.priceListId,
      );
}

final posCartProvider = NotifierProvider<PosCartController, PosCartState>(
  PosCartController.new,
);

@immutable
class PosCartPricing {
  const PosCartPricing({
    required this.discountMinor,
    required this.taxMinor,
    required this.totalMinor,
    this.promoSavingsMinor = 0,
    this.promotionsByVariant = const {},
  });

  final int discountMinor;
  final int taxMinor;
  final int totalMinor;
  final int promoSavingsMinor;
  final Map<String, PromotionApplication> promotionsByVariant;
}

final posCartPricingProvider = Provider<PosCartPricing>((ref) {
  final cart = ref.watch(posCartProvider);
  final shopInfo = ref.watch(shopInfoProvider).value;
  final promotions = ref.watch(posPromotionsProvider);
  final now = DateTime.now();
  final applications = <String, PromotionApplication>{};
  var promoSavingsMinor = 0;
  for (final line in cart.lines) {
    final application = PromotionRules.bestPromotion(
      promotions: promotions,
      productId: line.product.productId,
      categoryId: line.product.categoryId,
      quantity: line.quantity,
      unitPriceMinor: line.product.unitPriceMinor,
      now: now,
    );
    if (application != null) {
      applications[line.product.variantId] = application;
      promoSavingsMinor += application.savingMinor;
    }
  }
  SaleDiscountDraft? discount = cart.discount;
  if (discount == null &&
      shopInfo?.discountEnabled == true &&
      (shopInfo!.discountType == ShopDiscountType.percentage ||
          cart.subtotalMinor > 0)) {
    final configuredFixedDiscount = shopInfo.discountValue.round();
    discount = SaleDiscountDraft(
      type: shopInfo.discountType == ShopDiscountType.percentage
          ? SaleDiscountType.percentage
          : SaleDiscountType.fixed,
      value: shopInfo.discountType == ShopDiscountType.percentage
          ? (shopInfo.discountValue * 10000).round()
          : configuredFixedDiscount > cart.subtotalMinor
              ? cart.subtotalMinor
              : configuredFixedDiscount,
      reason: 'Default shop discount',
    );
  }
  final discountMinor = SaleRules.discountAmount(
    subtotalMinor: cart.subtotalMinor,
    discount: discount,
  );
  final rawTaxable = cart.subtotalMinor - discountMinor - promoSavingsMinor;
  final taxableMinor = rawTaxable < 0 ? 0 : rawTaxable;
  final taxBasisPoints = ((shopInfo?.taxPercentage ?? 0) * 10000).round();
  final taxMinor = SaleRules.taxAmount(
    taxableMinor: taxableMinor,
    taxBasisPoints: taxBasisPoints,
  );
  return PosCartPricing(
    discountMinor: discountMinor,
    taxMinor: taxMinor,
    totalMinor: taxableMinor + taxMinor,
    promoSavingsMinor: promoSavingsMinor,
    promotionsByVariant: applications,
  );
});

class PosCartController extends Notifier<PosCartState> {
  final Uuid _uuid = const Uuid();

  @override
  PosCartState build() => PosCartState(checkoutKey: _uuid.v4());

  Result<void> addProduct(PosProduct product, {String? priceListId}) {
    if (product.quantityOnHand <= 0) {
      return const FailureResult(
        ValidationFailure('This product is out of stock.'),
      );
    }
    final lines = [...state.lines];
    final index = lines.indexWhere(
      (line) => line.product.variantId == product.variantId,
    );
    if (index >= 0) {
      final current = lines[index];
      if (current.quantity >= product.quantityOnHand) {
        return FailureResult(
          ValidationFailure(
            'Only ${product.quantityOnHand} ${product.unitSymbol} available.',
          ),
        );
      }
      lines[index] = current.copyWith(quantity: current.quantity + 1);
    } else {
      lines.add(PosCartLine(product: product, quantity: 1));
    }
    state = state.copyWith(
      lines: lines,
      priceListId: state.lines.isEmpty ? priceListId : state.priceListId,
      clearPriceList: state.lines.isEmpty && priceListId == null,
    );
    return const Success(null);
  }

  /// Re-prices every cart line for a newly selected price list (or base
  /// prices when [priceListId] is null).
  void applyPriceList(String? priceListId, Map<String, int> prices) {
    final lines = [
      for (final line in state.lines)
        PosCartLine(
          product: line.product.withUnitPrice(
            prices[line.product.variantId] ?? line.product.basePriceMinor,
          ),
          quantity: line.quantity,
        ),
    ];
    state = state.copyWith(
      lines: lines,
      priceListId: priceListId,
      clearPriceList: priceListId == null,
    );
  }

  Result<void> setQuantity(String variantId, int quantity) {
    final lines = [...state.lines];
    final index = lines.indexWhere(
      (line) => line.product.variantId == variantId,
    );
    if (index < 0) {
      return const FailureResult(ValidationFailure('Cart item not found.'));
    }
    if (quantity <= 0) {
      lines.removeAt(index);
      state = state.copyWith(lines: lines);
      return const Success(null);
    }
    if (quantity > lines[index].product.quantityOnHand) {
      return FailureResult(
        ValidationFailure(
          'Only ${lines[index].product.quantityOnHand} '
          '${lines[index].product.unitSymbol} available.',
        ),
      );
    }
    lines[index] = lines[index].copyWith(quantity: quantity);
    state = state.copyWith(lines: lines);
    return const Success(null);
  }

  void remove(String variantId) {
    state = state.copyWith(
      lines: state.lines
          .where((line) => line.product.variantId != variantId)
          .toList(),
    );
  }

  void selectCustomer(CustomerSummary? customer) {
    state = customer == null
        ? state.copyWith(clearCustomer: true)
        : state.copyWith(customer: customer);
  }

  void setDiscount(SaleDiscountDraft? discount) {
    state = discount == null
        ? state.copyWith(clearDiscount: true)
        : state.copyWith(discount: discount);
  }

  void setNote(String note) => state = state.copyWith(note: note);

  Future<void> holdCurrent({required String label}) async {
    if (state.lines.isEmpty) throw StateError('The current cart is empty.');
    final scope = ref.read(heldCartScopeProvider);
    if (scope == null) throw StateError('Select a business and branch first.');
    final carts = await ref.read(heldCartStoreProvider).load(scope);
    carts.insert(
      0,
      _snapshot(state, label.trim().isEmpty ? 'Held sale' : label),
    );
    await ref.read(heldCartStoreProvider).save(scope, carts);
    clear();
    ref.invalidate(heldPosCartsProvider);
  }

  Future<void> restoreHeld(String cartId) async {
    final scope = ref.read(heldCartScopeProvider);
    if (scope == null) throw StateError('Select a business and branch first.');
    final store = ref.read(heldCartStoreProvider);
    final carts = await store.load(scope);
    final index = carts.indexWhere((cart) => cart.id == cartId);
    if (index < 0) throw StateError('That held cart no longer exists.');
    final selected = carts.removeAt(index);
    if (state.lines.isNotEmpty) {
      carts.insert(0, _snapshot(state, 'Swapped sale'));
    }
    await store.save(scope, carts);
    state = PosCartState(
      checkoutKey: selected.checkoutKey,
      lines: [
        for (final line in selected.lines)
          PosCartLine(
            product: PosProduct(
              variantId: line.variantId,
              productId: line.productId ?? '',
              categoryId: line.categoryId,
              productName: line.productName,
              variantName: line.variantName,
              sku: line.sku,
              barcode: line.barcode,
              unitSymbol: line.unitSymbol,
              quantityOnHand: line.quantityOnHand,
              unitPriceMinor: line.unitPriceMinor,
              baseUnitPriceMinor: line.baseUnitPriceMinor,
            ),
            quantity: line.quantity,
          ),
      ],
      customer: selected.customer,
      discount: selected.discount,
      note: selected.note,
      priceListId: selected.priceListId,
    );
    ref.invalidate(heldPosCartsProvider);
  }

  Future<void> deleteHeld(String cartId) async {
    final scope = ref.read(heldCartScopeProvider);
    if (scope == null) throw StateError('Select a business and branch first.');
    final store = ref.read(heldCartStoreProvider);
    final carts = await store.load(scope);
    carts.removeWhere((cart) => cart.id == cartId);
    await store.save(scope, carts);
    ref.invalidate(heldPosCartsProvider);
  }

  HeldPosCart _snapshot(PosCartState cart, String label) => HeldPosCart(
        id: _uuid.v4(),
        label: label,
        createdAt: DateTime.now(),
        checkoutKey: cart.checkoutKey,
        lines: [
          for (final line in cart.lines)
            HeldCartLine(
              variantId: line.product.variantId,
              productId: line.product.productId,
              categoryId: line.product.categoryId,
              productName: line.product.productName,
              variantName: line.product.variantName,
              sku: line.product.sku,
              barcode: line.product.barcode,
              unitSymbol: line.product.unitSymbol,
              quantityOnHand: line.product.quantityOnHand,
              quantity: line.quantity,
              unitPriceMinor: line.product.unitPriceMinor,
              baseUnitPriceMinor: line.product.basePriceMinor,
            ),
        ],
        customer: cart.customer,
        discount: cart.discount,
        note: cart.note,
        priceListId: cart.priceListId,
      );

  void clear() => state = PosCartState(checkoutKey: _uuid.v4());
}

final heldCartStoreProvider = Provider<HeldCartStore>(
  (ref) => const HeldCartStore(),
);

final heldCartScopeProvider = Provider<String?>((ref) {
  final session = ref.watch(sessionControllerProvider);
  final organizationId = session.business?.id;
  final branchId = session.branch?.id;
  final userId = session.user?.id;
  if (organizationId == null || branchId == null || userId == null) return null;
  return '$organizationId:$branchId:$userId';
});

final heldPosCartsProvider = FutureProvider<List<HeldPosCart>>((ref) {
  final scope = ref.watch(heldCartScopeProvider);
  if (scope == null) return Future.value(const []);
  return ref.watch(heldCartStoreProvider).load(scope);
});

final customerSearchProvider =
    NotifierProvider<CustomerSearchController, String>(
  CustomerSearchController.new,
);

class CustomerSearchController extends Notifier<String> {
  @override
  String build() => '';
  void setQuery(String value) => state = value;
}

final customersProvider = StreamProvider<List<CustomerSummary>>((ref) {
  final organizationId = ref.watch(sessionControllerProvider).business?.id;
  if (organizationId == null) return Stream.value(const []);
  return ref.watch(salesRepositoryProvider).watchCustomers(
        organizationId: organizationId,
        query: ref.watch(customerSearchProvider),
      );
});

@immutable
class SalesHistoryFilter {
  const SalesHistoryFilter({
    this.query = '',
    this.from,
    this.through,
    this.page = 0,
  });

  final String query;
  final DateTime? from;
  final DateTime? through;
  final int page;

  SalesHistoryFilter copyWith({
    String? query,
    DateTime? from,
    DateTime? through,
    bool clearDates = false,
    int? page,
  }) =>
      SalesHistoryFilter(
        query: query ?? this.query,
        from: clearDates ? null : from ?? this.from,
        through: clearDates ? null : through ?? this.through,
        page: page ?? this.page,
      );
}

final salesHistoryFilterProvider =
    NotifierProvider<SalesHistoryFilterController, SalesHistoryFilter>(
  SalesHistoryFilterController.new,
);

class SalesHistoryFilterController extends Notifier<SalesHistoryFilter> {
  @override
  SalesHistoryFilter build() => const SalesHistoryFilter();

  void setQuery(String query) => state = state.copyWith(query: query, page: 0);

  void setDates(DateTime? start, DateTime? end) => state = SalesHistoryFilter(
        query: state.query,
        from:
            start == null ? null : DateTime(start.year, start.month, start.day),
        through:
            end == null ? null : DateTime(end.year, end.month, end.day + 1),
      );

  void setPage(int page) => state = state.copyWith(page: page);
  void clear() => state = const SalesHistoryFilter();
}

const salesHistoryPageSize = 50;

final salesHistoryProvider = StreamProvider<List<SaleSummary>>((ref) {
  final session = ref.watch(sessionControllerProvider);
  final organizationId = session.business?.id;
  if (organizationId == null) return Stream.value(const []);
  final filter = ref.watch(salesHistoryFilterProvider);
  return ref.watch(salesRepositoryProvider).watchSales(
        organizationId: organizationId,
        branchId: session.branch?.id,
        query: filter.query,
        from: filter.from,
        through: filter.through,
        limit: salesHistoryPageSize + 1,
        offset: filter.page * salesHistoryPageSize,
      );
});

final dailySalesSummaryProvider = StreamProvider<DailySalesSummary>((ref) {
  final session = ref.watch(sessionControllerProvider);
  final organizationId = session.business?.id;
  final branchId = session.branch?.id;
  if (organizationId == null || branchId == null) {
    return Stream.value(DailySalesSummary.empty);
  }
  final repository = ref.watch(salesRepositoryProvider);
  final controller = StreamController<DateTime>();
  Timer? timer;
  void emitToday() {
    final now = DateTime.now();
    controller.add(DateTime(now.year, now.month, now.day));
    final nextDay = DateTime(now.year, now.month, now.day + 1);
    timer = Timer(nextDay.difference(now), emitToday);
  }

  emitToday();
  ref.onDispose(() {
    timer?.cancel();
    controller.close();
  });
  return controller.stream.asyncExpand(
    (day) => repository.watchDailySummary(
      organizationId: organizationId,
      branchId: branchId,
      day: day,
    ),
  );
});

final saleReceiptProvider = FutureProvider.family<SaleReceipt?, String>(
  (ref, saleId) {
    final organizationId = ref.watch(sessionControllerProvider).business?.id;
    if (organizationId == null) return Future.value();
    return ref.watch(salesRepositoryProvider).saleReceipt(
          organizationId: organizationId,
          saleId: saleId,
        );
  },
);

class SalesActions {
  SalesActions(this._ref);

  final Ref _ref;

  Future<Result<CompletedSale>> checkoutCash({
    required int tenderedMinor,
    List<SalePaymentDraft>? payments,
  }) async {
    final session = _ref.read(sessionControllerProvider);
    final organizationId = session.business?.id;
    final branchId = session.branch?.id;
    final userId = session.user?.id;
    if (organizationId == null || branchId == null || userId == null) {
      return const FailureResult(
        PermissionFailure('Select a business and branch before checkout.'),
      );
    }
    if (!session.can(ZxPermission.processSales.code)) {
      return const FailureResult(
        PermissionFailure('You are not allowed to process sales.'),
      );
    }
    final cart = _ref.read(posCartProvider);
    if (cart.discount != null &&
        !session.can(ZxPermission.applyDiscounts.code)) {
      return const FailureResult(
        PermissionFailure('You are not allowed to apply discounts.'),
      );
    }
    final deviceId = await _ref.read(deviceIdentityProvider).getOrCreate();
    final result = await _ref.read(salesRepositoryProvider).completeCashSale(
          organizationId: organizationId,
          userId: userId,
          deviceId: deviceId,
          draft: SaleDraft(
            branchId: branchId,
            lines: [
              for (final line in cart.lines)
                SaleLineDraft(
                  variantId: line.product.variantId,
                  quantity: line.quantity,
                  unitPriceMinor: line.product.unitPriceMinor,
                ),
            ],
            tenderedMinor: tenderedMinor,
            idempotencyKey: cart.checkoutKey,
            customerId: cart.customer?.id,
            discount: cart.discount,
            note: cart.note,
            payments: payments ?? const [],
            priceListId: cart.priceListId,
          ),
        );
    result.fold((_) {}, (_) => _ref.read(posCartProvider.notifier).clear());
    return result;
  }

  Future<Result<void>> voidSale({
    required String saleId,
    required String reason,
  }) async {
    final session = _ref.read(sessionControllerProvider);
    final organizationId = session.business?.id;
    final userId = session.user?.id;
    if (organizationId == null || userId == null) {
      return const FailureResult(
        PermissionFailure('Select a business before voiding a sale.'),
      );
    }
    if (!session.can(ZxPermission.voidSales.code)) {
      return const FailureResult(
        PermissionFailure('You are not allowed to void sales.'),
      );
    }
    final deviceId = await _ref.read(deviceIdentityProvider).getOrCreate();
    return _ref.read(salesRepositoryProvider).voidSale(
          organizationId: organizationId,
          userId: userId,
          deviceId: deviceId,
          saleId: saleId,
          reason: reason,
        );
  }

  Future<Result<String>> createCustomer({
    required String name,
    String? phone,
  }) async {
    final session = _ref.read(sessionControllerProvider);
    final organizationId = session.business?.id;
    if (organizationId == null) {
      return const FailureResult(
        PermissionFailure('Select a business before creating a customer.'),
      );
    }
    if (!session.can(ZxPermission.manageCustomers.code)) {
      return const FailureResult(
        PermissionFailure('You are not allowed to create customers.'),
      );
    }
    return _ref.read(salesRepositoryProvider).createCustomer(
          organizationId: organizationId,
          name: name,
          phone: phone,
        );
  }
}

final salesActionsProvider = Provider(SalesActions.new);
