import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../domain/entities/catalog_entities.dart';
import '../providers/product_providers.dart';

class ProductsPage extends ConsumerStatefulWidget {
  const ProductsPage({super.key});

  @override
  ConsumerState<ProductsPage> createState() => _ProductsPageState();
}

class _ProductsPageState extends ConsumerState<ProductsPage> {
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    Future.microtask(
      () => ref.read(productActionsProvider).ensureDefaultUnits(),
    );
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
          title: 'Products',
          subtitle:
              'Catalog, variants, SKUs and barcodes for ${session.business?.name ?? 'your shop'}.',
          action: Wrap(
            spacing: AppSpacing.sm,
            children: [
              OutlinedButton.icon(
                onPressed: () => context.go('/products/lookups'),
                icon: const Icon(Icons.tune),
                label: const Text('Categories & units'),
              ),
              if (canCreate)
                FilledButton.icon(
                  onPressed: () => context.go('/products/new'),
                  icon: const Icon(Icons.add),
                  label: const Text('New product'),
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
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Search by name, SKU or barcode',
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            SizedBox(
              width: 220,
              child: DropdownButtonFormField<String?>(
                initialValue: filter.categoryId,
                decoration: const InputDecoration(labelText: 'Category'),
                items: [
                  const DropdownMenuItem(
                    value: null,
                    child: Text('All categories'),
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
              label: const Text('Active only'),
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
              title: 'Could not load products',
              message: '$error',
              icon: Icons.error_outline,
            ),
            data: (items) => items.isEmpty
                ? ZxEmptyState(
                    title:
                        filter.query.isEmpty ? 'No products yet' : 'No matches',
                    message: filter.query.isEmpty
                        ? 'Create your first product to start selling.'
                        : 'Try a different name, SKU or barcode.',
                    icon: Icons.inventory_2_outlined,
                    action: canCreate && filter.query.isEmpty
                        ? FilledButton(
                            onPressed: () => context.go('/products/new'),
                            child: const Text('New product'),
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
    return ZxCard(
      padding: EdgeInsets.zero,
      child: SingleChildScrollView(
        child: SizedBox(
          width: double.infinity,
          child: DataTable(
            columns: [
              const DataColumn(label: Text('Product')),
              const DataColumn(label: Text('Category')),
              const DataColumn(label: Text('Variants')),
              const DataColumn(label: Text('Price')),
              if (showCost) const DataColumn(label: Text('Cost')),
              const DataColumn(label: Text('Status')),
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
                      Chip(
                        label: Text(product.isActive ? 'Active' : 'Inactive'),
                        visualDensity: VisualDensity.compact,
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
}
