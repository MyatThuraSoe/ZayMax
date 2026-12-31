import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../domain/entities/catalog_entities.dart';
import '../../domain/services/expiry_status.dart';
import '../providers/product_providers.dart';
import '../widgets/expiry_chip.dart';

class ProductsPage extends ConsumerStatefulWidget {
  const ProductsPage({super.key});

  @override
  ConsumerState<ProductsPage> createState() => _ProductsPageState();
}

class _ProductsPageState extends ConsumerState<ProductsPage> {
  final _search = TextEditingController();
  bool _urlSyncPending = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(
      () => ref.read(productActionsProvider).ensureDefaultUnits(),
    );
    _initFilterFromUrl();
    _search.text = ref.read(productFilterProvider).query;
    ref.listen(productFilterProvider, (_, filter) {
      if (!_urlSyncPending) {
        _urlSyncPending = true;
        _updateUrlFromFilter(filter);
        _urlSyncPending = false;
      }
    });
  }

  void _initFilterFromUrl() {
    final params =
        GoRouter.of(context).routeInformationProvider.value.uri.queryParameters;
    final controller = ref.read(productFilterProvider.notifier);
    if (params.containsKey('query')) {
      controller.setQuery(params['query']!);
    }
    if (params.containsKey('category')) {
      final cat = params['category']!;
      controller.setCategory(cat == 'null' || cat.isEmpty ? null : cat);
    }
    if (params.containsKey('activeOnly')) {
      if (params['activeOnly'] == 'true') {
        controller.toggleActiveOnly();
      }
    }
  }

  void _updateUrlFromFilter(ProductFilter filter) {
    final router = GoRouter.of(context);
    final params = <String, String>{
      'query': filter.query,
      if (filter.categoryId != null) 'category': filter.categoryId!,
      'activeOnly': filter.activeOnly.toString(),
    };
    final current =
        router.routeInformationProvider.value.uri.queryParameters;
    final differs =
        current['query'] != filter.query ||
        current['category'] != filter.categoryId ||
        current['activeOnly'] != filter.activeOnly.toString();
    if (differs) {
      router.replace(
        router.routeInformationProvider.value.uri
            .replace(queryParameters: params)
            .toString(),
      );
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final session = ref.watch(sessionControllerProvider);
    final products = ref.watch(productListProvider);
    final categories = ref.watch(categoriesProvider).value ?? const [];
    final filter = ref.watch(productFilterProvider);
    final canCreate = session.can(ZxPermission.createProducts.code);
    final canSeeCost = session.can(ZxPermission.viewCostPrices.code);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: l10n.navProducts,
          subtitle: l10n.productsSubtitle(
            session.business?.name ?? l10n.yourShop,
          ),
          action: Wrap(
            spacing: AppSpacing.sm,
            children: [
              OutlinedButton.icon(
                onPressed: () => context.go('/products/lookups'),
                icon: const Icon(Icons.tune),
                label: Text(l10n.categoriesAndUnits),
              ),
              if (canCreate)
                FilledButton.icon(
                  onPressed: () => context.go('/products/new'),
                  icon: const Icon(Icons.add),
                  label: Text(l10n.newProduct),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _search,
                onChanged: ref.read(productFilterProvider.notifier).setQuery,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: l10n.productSearchHint,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            SizedBox(
              width: 220,
              child: DropdownButtonFormField<String?>(
                initialValue: filter.categoryId,
                decoration: InputDecoration(labelText: l10n.category),
                items: [
                  DropdownMenuItem(
                    value: null,
                    child: Text(l10n.allCategories),
                  ),
                  for (final category in categories)
                    DropdownMenuItem(
                      value: category.id,
                      child: Text(category.name),
                    ),
                ],
                onChanged: ref.read(productFilterProvider.notifier).setCategory,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            FilterChip(
              label: Text(l10n.activeOnly),
              selected: filter.activeOnly,
              onSelected: (_) =>
                  ref.read(productFilterProvider.notifier).toggleActiveOnly(),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        Expanded(
          child: products.when(
            loading: () => const ZxLoading(),
            error: (error, _) => ZxEmptyState(
              title: l10n.productsLoadErrorPage,
              message: '$error',
              icon: Icons.error_outline,
            ),
            data: (items) => items.isEmpty
                ? ZxEmptyState(
                    title: filter.query.isEmpty
                        ? l10n.noProductsYetPage
                        : l10n.noMatches,
                    message: filter.query.isEmpty
                        ? l10n.productsEmptyHint
                        : l10n.tryProductSearch,
                    icon: Icons.inventory_2_outlined,
                    action: canCreate && filter.query.isEmpty
                        ? FilledButton(
                            onPressed: () => context.go('/products/new'),
                            child: Text(l10n.newProduct),
                          )
                        : null,
                  )
                : _ProductTable(products: items, showCost: canSeeCost),
          ),
        ),
      ],
    );
  }
}

class _ProductTable extends StatelessWidget {
  const _ProductTable({required this.products, required this.showCost});
  final List<ProductDetail> products;
  final bool showCost;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return ZxCard(
      padding: EdgeInsets.zero,
      child: SingleChildScrollView(
        child: SizedBox(
          width: double.infinity,
          child: DataTable(
            columns: [
              DataColumn(label: Text(l10n.product)),
              DataColumn(label: Text(l10n.category)),
              DataColumn(label: Text(l10n.variants)),
              DataColumn(label: Text(l10n.price)),
              if (showCost) DataColumn(label: Text(l10n.cost)),
              DataColumn(label: Text(l10n.status)),
            ],
            rows: [
              for (final product in products)
                DataRow(
                  onSelectChanged: (_) => context.go('/products/${product.id}'),
                  cells: [
                    DataCell(
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            product.name,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            product.variants.isEmpty
                                ? '-'
                                : product.variants.first.sku,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    DataCell(Text(product.categoryName ?? '-')),
                    DataCell(
                      Text(
                        product.hasVariants
                            ? '${product.variantCount}'
                            : 'Simple',
                      ),
                    ),
                    DataCell(
                      Text(
                        product.lowestSellingPriceMinor == null
                            ? '-'
                            : Money(product.lowestSellingPriceMinor!).format(),
                      ),
                    ),
                    if (showCost)
                      DataCell(
                        Text(
                          product.variants.isEmpty
                              ? '-'
                              : Money(product.variants.first.costPriceMinor)
                                  .format(),
                        ),
                      ),
                    DataCell(
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Chip(
                            label: Text(
                              product.isActive ? l10n.active : l10n.inactive,
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                          ..._expiryChips(product),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _expiryChips(ProductDetail product) {
    final seen = <String>{};
    final chips = <Widget>[];
    for (final variant in product.variants) {
      if (!variant.hasExpiry) continue;
      final status = variant.expiryStatus;
      if (status != ExpiryStatus.expired && status != ExpiryStatus.expiring) {
        continue;
      }
      if (!seen.add(status.code)) continue;
      chips.add(
        ExpiryStatusChip(
          status: status,
          expiryDate: variant.expiryDate,
        ),
      );
    }
    return chips;
  }
}
