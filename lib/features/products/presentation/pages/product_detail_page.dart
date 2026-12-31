import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../core/widgets/charts/charts.dart';
import '../../../../core/theme/chart_colors.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../domain/entities/catalog_entities.dart';
import '../providers/product_providers.dart';
import '../widgets/expiry_chip.dart';

class ProductDetailPage extends ConsumerWidget {
  final String variantId;

  const ProductDetailPage({
    super.key,
    required this.variantId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionControllerProvider);
    final canViewCostPrices = session.can(ZxPermission.viewCostPrices.code);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Product Detail'),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit),
            onPressed: () => context.push('/products/$variantId/edit'),
            tooltip: 'Edit',
          ),
        ],
      ),
      body: ListView(
        children: [
          // Profile card
          _ProductProfileCard(variantId: variantId),
          const SizedBox(height: AppSpacing.xl),
          // KPI row
          _ProductKpiRow(variantId: variantId),
          const SizedBox(height: AppSpacing.xl),
          // Revenue trend chart
          _RevenueTrendChart(variantId: variantId),
          const SizedBox(height: AppSpacing.xl),
          // Day×hour sales heatmap (placeholder)
          _SalesHeatmapCard(variantId: variantId),
          const SizedBox(height: AppSpacing.xl),
          // Unified price history
          _PriceHistoryCard(
            variantId: variantId,
            canViewCostPrices: canViewCostPrices,
          ),
          const SizedBox(height: AppSpacing.xl),
          // Stock ledger
          _StockLedgerCard(variantId: variantId),
          const SizedBox(height: AppSpacing.xl),
          // Frequently bought together
          _FrequentlyBoughtTogetherCard(variantId: variantId),
          const SizedBox(height: AppSpacing.xl),
          // Top customers
          _TopCustomersCard(variantId: variantId),
          const SizedBox(height: AppSpacing.xl),
        ],
      ),
    );
  }
}

class _ProductProfileCard extends ConsumerWidget {
  final String variantId;

  const _ProductProfileCard({required this.variantId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final product = ref.watch(productByVariantIdProvider(variantId)).value;
    ProductVariantDetail? variant;
    if (product != null) {
      for (final item in product.variants) {
        if (item.id == variantId) {
          variant = item;
          break;
        }
      }
    }
    final chips = <Widget>[
      if (product?.categoryName != null)
        Chip(label: Text(product!.categoryName!)),
      if (product?.brandName != null) Chip(label: Text(product!.brandName!)),
      if (product != null) Chip(label: Text(product.unitName)),
      if (variant != null && variant.hasExpiry)
        ExpiryStatusChip(
          status: variant.expiryStatus,
          expiryDate: variant.expiryDate,
        ),
    ];
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: ZxCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 100,
                  height: 100,
                  decoration: BoxDecoration(
                    color:
                        Theme.of(context).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.image),
                ),
                const SizedBox(width: AppSpacing.lg),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        product?.name ?? 'Product Name',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      if (variant?.name != null &&
                          variant!.name!.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          variant.name!,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        children: chips.isEmpty
                            ? [
                                const Chip(label: Text('Category')),
                                const Chip(label: Text('Brand')),
                                const Chip(label: Text('Unit')),
                              ]
                            : chips,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'SKU',
                                  style: Theme.of(context).textTheme.labelSmall,
                                ),
                                Text(variant?.sku ?? 'SKU-12345'),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Selling Price',
                                  style: Theme.of(context).textTheme.labelSmall,
                                ),
                                Text(
                                  variant == null
                                      ? '50,000 Ks'
                                      : Money(variant.sellingPriceMinor)
                                          .format(),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            Wrap(
              spacing: AppSpacing.md,
              children: [
                OutlinedButton.icon(
                  onPressed: () {},
                  icon: const Icon(Icons.edit),
                  label: const Text('Edit'),
                ),
                OutlinedButton.icon(
                  onPressed: () {},
                  icon: const Icon(Icons.inventory_2),
                  label: const Text('Adjust Stock'),
                ),
                OutlinedButton.icon(
                  onPressed: () {},
                  icon: const Icon(Icons.shopping_cart),
                  label: const Text('Order More'),
                ),
                OutlinedButton.icon(
                  onPressed: () {},
                  icon: const Icon(Icons.print),
                  label: const Text('Print Label'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ProductKpiRow extends ConsumerWidget {
  final String variantId;

  const _ProductKpiRow({required this.variantId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Row(
        children: [
          Expanded(
            child: KpiCard(
              caption: 'Units Sold',
              value: '1,250',
              onTap: () {},
            ),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: KpiCard(
              caption: 'Revenue',
              value: '62,500,000',
              unit: 'Ks',
              onTap: () {},
            ),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: KpiCard(
              caption: 'Gross Profit',
              value: '15,750,000',
              unit: 'Ks',
              onTap: () {},
            ),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: KpiCard(
              caption: 'Stock',
              value: '48',
              onTap: () {},
            ),
          ),
        ],
      ),
    );
  }
}

class _RevenueTrendChart extends ConsumerWidget {
  final String variantId;

  const _RevenueTrendChart({required this.variantId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: AppTrendChart(
        title: 'Revenue Trend (30 days)',
        data: List.generate(
          30,
          (i) => TrendDataPoint(
            date: DateTime.now().subtract(Duration(days: 29 - i)),
            value:
                (2000000 + (i * 100000 * (i % 2 == 0 ? 1 : -0.5))).toDouble(),
          ),
        ),
        yAxisFormatter: (value) => Money(value.toInt()).format(),
      ),
    );
  }
}

class _SalesHeatmapCard extends StatefulWidget {
  final String variantId;

  const _SalesHeatmapCard({required this.variantId});

  @override
  State<_SalesHeatmapCard> createState() => _SalesHeatmapCardState();
}

class _SalesHeatmapCardState extends State<_SalesHeatmapCard> {
  String selectedRange = '30d';

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: ZxCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Sales by Day & Hour',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment<String>(value: '7d', label: Text('7d')),
                    ButtonSegment<String>(value: '30d', label: Text('30d')),
                    ButtonSegment<String>(value: '365d', label: Text('365d')),
                    ButtonSegment<String>(value: 'all', label: Text('All')),
                  ],
                  selected: {selectedRange},
                  onSelectionChanged: (Set<String> newSelection) {
                    setState(() {
                      selectedRange = newSelection.first;
                    });
                  },
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            Container(
              height: 200,
              decoration: BoxDecoration(
                border: Border.all(color: Theme.of(context).dividerColor),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Center(
                child: Text(
                  'Day×Hour Heatmap ($selectedRange)',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PriceHistoryCard extends ConsumerWidget {
  final String variantId;
  final bool canViewCostPrices;

  const _PriceHistoryCard({
    required this.variantId,
    required this.canViewCostPrices,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: ZxCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Price History',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.md),
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: 5,
              separatorBuilder: (_, __) => const Divider(),
              itemBuilder: (context, index) {
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Chip(
                    label: const Text('Selling'),
                    backgroundColor: Theme.of(context)
                        .extension<ChartColors>()
                        ?.sellingPrice,
                  ),
                  title: const Text('50,000 Ks → 55,000 Ks'),
                  subtitle: const Text('Updated by Admin • 2 days ago'),
                  trailing: Text(
                    '+10%',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: Colors.green,
                        ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _StockLedgerCard extends ConsumerWidget {
  final String variantId;

  const _StockLedgerCard({required this.variantId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chartColors = Theme.of(context).extension<ChartColors>()!;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: ZxCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Stock Ledger',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                TextButton(
                  onPressed: () {},
                  child: const Text('View all'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: 5,
              separatorBuilder: (_, __) => const Divider(),
              itemBuilder: (context, index) {
                final isIncoming = index % 2 == 0;
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Chip(
                    label: Text(isIncoming ? '+50' : '−30'),
                    backgroundColor: isIncoming
                        ? chartColors.stockInPositive
                        : chartColors.stockOutNegative,
                    labelStyle: const TextStyle(color: Colors.white),
                  ),
                  title: Text(
                    isIncoming ? 'Stock In' : 'Stock Out',
                  ),
                  subtitle: Text('Purchase #${index + 1} • 3 days ago'),
                  trailing: Chip(
                    label: Text(isIncoming ? 'Purchase' : 'Sale'),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _FrequentlyBoughtTogetherCard extends ConsumerWidget {
  final String variantId;

  const _FrequentlyBoughtTogetherCard({required this.variantId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: ZxCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Frequently Bought Together',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.md),
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: 5,
              itemBuilder: (context, index) {
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Related Product ${index + 1}'),
                  subtitle: Text('${120 - index * 20} co-sales'),
                  trailing: const Icon(Icons.arrow_outward, size: 20),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _TopCustomersCard extends ConsumerWidget {
  final String variantId;

  const _TopCustomersCard({required this.variantId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: ZxCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Top Customers',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                TextButton(
                  onPressed: () {},
                  child: const Text('View all'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: 5,
              itemBuilder: (context, index) {
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    child: Text('${index + 1}'),
                  ),
                  title: Text('Customer ${index + 1}'),
                  subtitle: Text('${100 - index * 15} units purchased'),
                  trailing: const Icon(Icons.arrow_outward, size: 20),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
