import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/config/app_config.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../inventory/presentation/providers/inventory_providers.dart';
import '../../../products/presentation/providers/product_providers.dart';

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionControllerProvider);
    final products = ref.watch(productListProvider).value ?? const [];
    final lowStockCount = ref.watch(lowStockCountProvider);

    return ListView(
      children: [
        PageHeader(
          title: 'Dashboard',
          subtitle: AppConfig.tagline,
          action: session.can(ZxPermission.createProducts.code)
              ? FilledButton.icon(
                  onPressed: () => context.go('/products/new'),
                  icon: const Icon(Icons.add),
                  label: const Text('New product'),
                )
              : null,
        ),
        const SizedBox(height: AppSpacing.xl),
        Wrap(
          spacing: AppSpacing.lg,
          runSpacing: AppSpacing.lg,
          children: [
            _MetricCard(
              label: 'Products',
              value: '${products.length}',
              icon: Icons.inventory_2_outlined,
              onTap: () => context.go('/products'),
            ),
            _MetricCard(
              label: 'Active variants',
              value:
                  '${products.expand((product) => product.variants).where((variant) => variant.isActive).length}',
              icon: Icons.style_outlined,
            ),
            const _MetricCard(
              label: "Today's sales",
              value: 'Not available',
              icon: Icons.point_of_sale_outlined,
            ),
            _MetricCard(
              label: 'Low stock',
              value: '$lowStockCount',
              icon: Icons.warning_amber_outlined,
              warning: lowStockCount > 0,
              onTap: () {
                final controller = ref.read(inventoryFilterProvider.notifier);
                final filter = ref.read(inventoryFilterProvider);
                if (!filter.lowStockOnly) controller.toggleLowStock();
                context.go('/inventory');
              },
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
        ZxCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Workspace', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: AppSpacing.md),
              Text('Business: ${session.business?.name ?? '-'}'),
              Text('Branch: ${session.branch?.name ?? '-'}'),
              Text('Signed in as: ${session.user?.displayName ?? '-'}'),
              Text('Granted permissions: ${session.permissions.length}'),
            ],
          ),
        ),
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
    this.onTap,
    this.warning = false,
  });

  final String label;
  final String value;
  final IconData icon;
  final VoidCallback? onTap;
  final bool warning;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 230,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: ZxCard(
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: warning
                      ? Theme.of(context).colorScheme.errorContainer
                      : null,
                  child: Icon(
                    icon,
                    color: warning
                        ? Theme.of(context).colorScheme.onErrorContainer
                        : null,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        value,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}
