import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../providers/purchase_providers.dart';

class CreatePurchasePage extends ConsumerStatefulWidget {
  const CreatePurchasePage({super.key});

  @override
  ConsumerState<CreatePurchasePage> createState() => _CreatePurchasePageState();
}

class _CreatePurchasePageState extends ConsumerState<CreatePurchasePage> {
  final _invoiceController = TextEditingController();
  final _noteController = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _invoiceController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cart = ref.watch(purchaseCartProvider);
    final suppliers = ref.watch(suppliersProvider);
    final products = ref.watch(purchaseProductsProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'New purchase',
          subtitle: 'Draft a supplier order, then receive it into stock.',
          action: OutlinedButton.icon(
            onPressed: () => context.go('/purchases'),
            icon: const Icon(Icons.arrow_back),
            label: const Text('All purchases'),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ZxSearchField(
                      hint: 'Search products to add',
                      onChanged: (value) => ref
                          .read(purchaseSearchProvider.notifier)
                          .setQuery(value),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Expanded(
                      child: products.when(
                        loading: () => const ZxLoading(),
                        error: (error, _) => ZxEmptyState(
                          title: 'Could not load products',
                          message: '$error',
                          icon: Icons.error_outline,
                        ),
                        data: (rows) => rows.isEmpty
                            ? const ZxEmptyState(
                                title: 'No products',
                                message:
                                    'Create products first, then record purchases.',
                                icon: Icons.inventory_2_outlined,
                              )
                            : ListView.separated(
                                itemCount: rows.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: AppSpacing.xs),
                                itemBuilder: (context, index) {
                                  final product = rows[index];
                                  return ListTile(
                                    title: Text(product.displayName),
                                    subtitle: Text(product.sku),
                                    trailing: IconButton(
                                      icon: const Icon(
                                        Icons.add_circle_outline,
                                      ),
                                      onPressed: () => ref
                                          .read(purchaseCartProvider.notifier)
                                          .add(product),
                                    ),
                                  );
                                },
                              ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                flex: 2,
                child: ZxCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Purchase order',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      suppliers.when(
                        loading: () => const LinearProgressIndicator(),
                        error: (error, _) => Text('$error'),
                        data: (rows) => rows.isEmpty
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(l10n.addSupplierBeforePurchase),
                                  TextButton.icon(
                                    onPressed: () =>
                                        context.go('/purchases/suppliers'),
                                    icon: const Icon(Icons.people_alt_outlined),
                                    label: Text(l10n.manageSuppliers),
                                  ),
                                ],
                              )
                            : DropdownButtonFormField<String>(
                                initialValue: cart.supplier?.id,
                                decoration: const InputDecoration(
                                  labelText: 'Supplier',
                                ),
                                items: [
                                  for (final supplier in rows)
                                    DropdownMenuItem(
                                      value: supplier.id,
                                      child: Text(supplier.name),
                                    ),
                                ],
                                onChanged: (value) {
                                  if (value == null) return;
                                  final supplier = rows.firstWhere(
                                    (item) => item.id == value,
                                  );
                                  ref
                                      .read(purchaseCartProvider.notifier)
                                      .selectSupplier(supplier);
                                },
                              ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      ZxTextField(
                        controller: _invoiceController,
                        label: 'Supplier invoice no. (optional)',
                      ),
                      const Divider(height: AppSpacing.xl),
                      Expanded(
                        child: cart.lines.isEmpty
                            ? const Center(child: Text('No items added yet.'))
                            : ListView(
                                children: [
                                  for (final line in cart.lines)
                                    _CartLineTile(
                                      key: ValueKey(line.product.variantId),
                                      variantId: line.product.variantId,
                                      name: line.product.displayName,
                                      quantity: line.quantity,
                                      unitCostMinor: line.unitCostMinor,
                                    ),
                                ],
                              ),
                      ),
                      const Divider(height: AppSpacing.lg),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Total',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            Money(cart.totalMinor).format(),
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      FilledButton.icon(
                        onPressed: cart.lines.isEmpty || _saving ? null : _save,
                        icon: const Icon(Icons.save_outlined),
                        label: Text(_saving ? 'Saving...' : 'Save draft'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final result = await ref.read(purchaseActionsProvider).createPurchase(
          supplierInvoiceNumber: _invoiceController.text,
          note: _noteController.text,
        );
    if (!mounted) return;
    setState(() => _saving = false);
    result.fold(
      (failure) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failure.message)),
      ),
      (purchaseId) => context.go('/purchases/$purchaseId'),
    );
  }
}

class _CartLineTile extends ConsumerWidget {
  const _CartLineTile({
    required this.variantId,
    required this.name,
    required this.quantity,
    required this.unitCostMinor,
    super.key,
  });

  final String variantId;
  final String name;
  final int quantity;
  final int unitCostMinor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(purchaseCartProvider.notifier);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(name)),
          SizedBox(
            width: 60,
            child: TextFormField(
              initialValue: '$quantity',
              textAlign: TextAlign.center,
              keyboardType: TextInputType.number,
              decoration:
                  const InputDecoration(isDense: true, labelText: 'Qty'),
              onFieldSubmitted: (value) => controller.update(
                variantId,
                quantity: int.tryParse(value) ?? quantity,
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 96,
            child: TextFormField(
              initialValue: '$unitCostMinor',
              textAlign: TextAlign.center,
              keyboardType: TextInputType.number,
              decoration:
                  const InputDecoration(isDense: true, labelText: 'Cost'),
              onFieldSubmitted: (value) => controller.update(
                variantId,
                unitCostMinor: int.tryParse(value) ?? unitCostMinor,
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => controller.update(variantId, quantity: 0),
          ),
        ],
      ),
    );
  }
}
