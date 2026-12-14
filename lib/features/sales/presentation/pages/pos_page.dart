import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../domain/entities/sales_entities.dart';
import '../../domain/services/sale_rules.dart';
import '../providers/sales_providers.dart';

class PosPage extends ConsumerStatefulWidget {
  const PosPage({super.key});

  @override
  ConsumerState<PosPage> createState() => _PosPageState();
}

class _PosPageState extends ConsumerState<PosPage> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final products = ref.watch(posProductsProvider);
    final cart = ref.watch(posCartProvider);
    final session = ref.watch(sessionControllerProvider);
    final wide = MediaQuery.sizeOf(context).width >= 1250;
    final productPanel = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Point of sale',
          subtitle: 'Search, scan and complete a cash sale offline.',
          action: OutlinedButton.icon(
            onPressed: () => context.go('/sales'),
            icon: const Icon(Icons.receipt_long_outlined),
            label: const Text('Sales history'),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        TextField(
          controller: _search,
          autofocus: true,
          onChanged: ref.read(posSearchProvider.notifier).setQuery,
          onSubmitted: (_) => _addExactBarcodeMatch(),
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            hintText: 'Search product, SKU or scan barcode',
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(
                    onPressed: () {
                      _search.clear();
                      ref.read(posSearchProvider.notifier).clear();
                      setState(() {});
                    },
                    icon: const Icon(Icons.clear),
                  ),
          ),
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
                    title: 'No products found',
                    message:
                        'Create active products or try another name, SKU or barcode.',
                    icon: Icons.search_off,
                  )
                : GridView.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: wide ? 3 : 2,
                      mainAxisExtent: 155,
                      crossAxisSpacing: AppSpacing.md,
                      mainAxisSpacing: AppSpacing.md,
                    ),
                    itemCount: rows.length,
                    itemBuilder: (context, index) => _ProductTile(
                      product: rows[index],
                      onTap: () => _add(rows[index]),
                    ),
                  ),
          ),
        ),
      ],
    );
    final cartPanel = _CartPanel(
      cart: cart,
      canDiscount: session.can(ZxPermission.applyDiscounts.code),
      onCustomer: _chooseCustomer,
      onDiscount: _setDiscount,
      onCheckout: _checkout,
    );

    return wide
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 3, child: productPanel),
              const SizedBox(width: AppSpacing.lg),
              SizedBox(width: 430, child: cartPanel),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 3, child: productPanel),
              const SizedBox(height: AppSpacing.md),
              Expanded(flex: 2, child: cartPanel),
            ],
          );
  }

  void _addExactBarcodeMatch() {
    final query = _search.text.trim();
    final products = ref.read(posProductsProvider).value ?? const [];
    for (final product in products) {
      if (product.barcode == query || product.sku == query) {
        _add(product);
        _search.clear();
        ref.read(posSearchProvider.notifier).clear();
        setState(() {});
        return;
      }
    }
  }

  void _add(PosProduct product) {
    final result = ref.read(posCartProvider.notifier).addProduct(product);
    result.fold(
      (failure) => _message(failure.message),
      (_) {},
    );
  }

  Future<void> _chooseCustomer() async {
    final customer = await showDialog<CustomerSummary?>(
      context: context,
      builder: (_) => const _CustomerDialog(),
    );
    if (customer != null) {
      ref.read(posCartProvider.notifier).selectCustomer(customer);
    }
  }

  Future<void> _setDiscount() async {
    final discount = await showDialog<SaleDiscountDraft?>(
      context: context,
      builder: (_) => _DiscountDialog(
        subtotalMinor: ref.read(posCartProvider).subtotalMinor,
      ),
    );
    if (discount != null) {
      ref.read(posCartProvider.notifier).setDiscount(discount);
    }
  }

  Future<void> _checkout() async {
    final cart = ref.read(posCartProvider);
    if (cart.lines.isEmpty) {
      _message('Add at least one product to the cart.');
      return;
    }
    final tendered = await showDialog<int>(
      context: context,
      builder: (_) => _CashCheckoutDialog(totalMinor: cart.totalMinor),
    );
    if (tendered == null) return;
    final result = await ref
        .read(salesActionsProvider)
        .checkoutCash(tenderedMinor: tendered);
    if (!mounted) return;
    await result.fold(
      (failure) async => _message(failure.message),
      (sale) async {
        await showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (_) => _SaleCompleteDialog(sale: sale),
        );
      },
    );
  }

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }
}

class _ProductTile extends StatelessWidget {
  const _ProductTile({required this.product, required this.onTap});

  final PosProduct product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final unavailable = product.quantityOnHand <= 0;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: unavailable ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      product.displayName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  Icon(
                    unavailable ? Icons.block : Icons.add_circle_outline,
                    color: unavailable
                        ? Theme.of(context).colorScheme.error
                        : Theme.of(context).colorScheme.primary,
                  ),
                ],
              ),
              const Spacer(),
              Text(
                Money(product.unitPriceMinor).format(),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                '${product.sku} · ${product.quantityOnHand} ${product.unitSymbol} on hand',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CartPanel extends ConsumerWidget {
  const _CartPanel({
    required this.cart,
    required this.canDiscount,
    required this.onCustomer,
    required this.onDiscount,
    required this.onCheckout,
  });

  final PosCartState cart;
  final bool canDiscount;
  final VoidCallback onCustomer;
  final VoidCallback onDiscount;
  final VoidCallback onCheckout;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ZxCard(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  Text(
                    'Current sale',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: cart.lines.isEmpty
                        ? null
                        : ref.read(posCartProvider.notifier).clear,
                    child: const Text('Clear'),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: cart.lines.isEmpty
                  ? const ZxEmptyState(
                      title: 'Cart is empty',
                      message: 'Choose a product or scan its barcode.',
                      icon: Icons.shopping_cart_outlined,
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      itemCount: cart.lines.length,
                      separatorBuilder: (_, __) => const Divider(),
                      itemBuilder: (context, index) {
                        final line = cart.lines[index];
                        return _CartLineTile(line: line);
                      },
                    ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      OutlinedButton.icon(
                        onPressed: onCustomer,
                        icon: const Icon(Icons.person_outline),
                        label: Text(cart.customer?.name ?? 'Customer'),
                      ),
                      if (cart.customer != null)
                        IconButton(
                          tooltip: 'Remove customer',
                          onPressed: () => ref
                              .read(posCartProvider.notifier)
                              .selectCustomer(null),
                          icon: const Icon(Icons.person_remove_outlined),
                        ),
                      if (canDiscount)
                        OutlinedButton.icon(
                          onPressed: cart.lines.isEmpty ? null : onDiscount,
                          icon: const Icon(Icons.percent),
                          label: Text(
                            cart.discount == null
                                ? 'Discount'
                                : 'Edit discount',
                          ),
                        ),
                      if (cart.discount != null)
                        IconButton(
                          tooltip: 'Remove discount',
                          onPressed: () => ref
                              .read(posCartProvider.notifier)
                              .setDiscount(null),
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _TotalRow(label: 'Subtotal', amount: cart.subtotalMinor),
                  if (cart.discountMinor > 0)
                    _TotalRow(
                      label: 'Discount',
                      amount: -cart.discountMinor,
                    ),
                  const Divider(),
                  _TotalRow(
                    label: 'Total',
                    amount: cart.totalMinor,
                    prominent: true,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  FilledButton.icon(
                    onPressed: cart.lines.isEmpty ? null : onCheckout,
                    icon: const Icon(Icons.payments_outlined),
                    label: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 5),
                      child: Text('Cash checkout'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

class _CartLineTile extends ConsumerWidget {
  const _CartLineTile({required this.line});
  final PosCartLine line;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  line.product.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  '${Money(line.product.unitPriceMinor).format()} each',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: () => ref
                .read(posCartProvider.notifier)
                .setQuantity(line.product.variantId, line.quantity - 1),
            icon: const Icon(Icons.remove_circle_outline),
          ),
          SizedBox(
            width: 28,
            child: Text('${line.quantity}', textAlign: TextAlign.center),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: () {
              final result = ref
                  .read(posCartProvider.notifier)
                  .setQuantity(line.product.variantId, line.quantity + 1);
              result.fold(
                (failure) => ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(failure.message)),
                ),
                (_) {},
              );
            },
            icon: const Icon(Icons.add_circle_outline),
          ),
          SizedBox(
            width: 95,
            child: Text(
              Money(line.lineTotalMinor).format(),
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      );
}

class _TotalRow extends StatelessWidget {
  const _TotalRow({
    required this.label,
    required this.amount,
    this.prominent = false,
  });

  final String label;
  final int amount;
  final bool prominent;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style:
                    prominent ? Theme.of(context).textTheme.titleLarge : null,
              ),
            ),
            Text(
              Money(amount).format(),
              style: prominent ? Theme.of(context).textTheme.titleLarge : null,
            ),
          ],
        ),
      );
}

class _CustomerDialog extends ConsumerWidget {
  const _CustomerDialog();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final customers = ref.watch(customersProvider);
    return AlertDialog(
      title: const Text('Select customer'),
      content: SizedBox(
        width: 480,
        height: 460,
        child: Column(
          children: [
            TextField(
              onChanged: ref.read(customerSearchProvider.notifier).setQuery,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search name or phone',
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Expanded(
              child: customers.when(
                loading: () => const ZxLoading(),
                error: (error, _) => Center(child: Text('$error')),
                data: (rows) => rows.isEmpty
                    ? const ZxEmptyState(
                        title: 'No customers found',
                        message: 'Continue as a walk-in customer.',
                        icon: Icons.people_outline,
                      )
                    : ListView.builder(
                        itemCount: rows.length,
                        itemBuilder: (context, index) {
                          final customer = rows[index];
                          return ListTile(
                            leading: const CircleAvatar(
                              child: Icon(Icons.person_outline),
                            ),
                            title: Text(customer.name),
                            subtitle: customer.phone == null
                                ? null
                                : Text(customer.phone!),
                            onTap: () => Navigator.pop(context, customer),
                          );
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}

class _DiscountDialog extends StatefulWidget {
  const _DiscountDialog({required this.subtotalMinor});
  final int subtotalMinor;

  @override
  State<_DiscountDialog> createState() => _DiscountDialogState();
}

class _DiscountDialogState extends State<_DiscountDialog> {
  SaleDiscountType _type = SaleDiscountType.fixed;
  final _value = TextEditingController();
  final _reason = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _value.dispose();
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Apply sale discount'),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<SaleDiscountType>(
                initialValue: _type,
                decoration: const InputDecoration(labelText: 'Discount type'),
                items: [
                  for (final type in SaleDiscountType.values)
                    DropdownMenuItem(value: type, child: Text(type.label)),
                ],
                onChanged: (value) => setState(() => _type = value!),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: _value,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: _type == SaleDiscountType.fixed
                      ? 'Amount (MMK)'
                      : 'Percentage',
                  errorText: _error,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: _reason,
                decoration: const InputDecoration(
                  labelText: 'Reason (optional)',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(onPressed: _submit, child: const Text('Apply')),
        ],
      );

  void _submit() {
    final parsed = int.tryParse(_value.text.trim());
    if (parsed == null || parsed <= 0) {
      setState(() => _error = 'Enter a value above zero.');
      return;
    }
    final storedValue =
        _type == SaleDiscountType.percentage ? parsed * 100 : parsed;
    final draft = SaleDiscountDraft(
      type: _type,
      value: storedValue,
      reason: _reason.text,
    );
    try {
      SaleRules.discountAmount(
        subtotalMinor: widget.subtotalMinor,
        discount: draft,
      );
      Navigator.pop(context, draft);
    } on ArgumentError catch (error) {
      setState(() => _error = error.message.toString());
    }
  }
}

class _CashCheckoutDialog extends StatefulWidget {
  const _CashCheckoutDialog({required this.totalMinor});
  final int totalMinor;

  @override
  State<_CashCheckoutDialog> createState() => _CashCheckoutDialogState();
}

class _CashCheckoutDialogState extends State<_CashCheckoutDialog> {
  late final TextEditingController _tendered = TextEditingController(
    text: widget.totalMinor.toString(),
  );
  String? _error;

  @override
  void dispose() {
    _tendered.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final parsed = int.tryParse(_tendered.text) ?? 0;
    final change = parsed >= widget.totalMinor ? parsed - widget.totalMinor : 0;
    return AlertDialog(
      title: const Text('Cash checkout'),
      content: SizedBox(
        width: 390,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _TotalRow(
              label: 'Amount due',
              amount: widget.totalMinor,
              prominent: true,
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _tendered,
              autofocus: true,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() => _error = null),
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: 'Cash tendered (MMK)',
                errorText: _error,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            _TotalRow(label: 'Change due', amount: change),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Complete sale')),
      ],
    );
  }

  void _submit() {
    final value = int.tryParse(_tendered.text.trim());
    if (value == null || value < widget.totalMinor) {
      setState(() => _error = 'Tendered cash must cover the sale total.');
      return;
    }
    Navigator.pop(context, value);
  }
}

class _SaleCompleteDialog extends StatelessWidget {
  const _SaleCompleteDialog({required this.sale});
  final CompletedSale sale;

  @override
  Widget build(BuildContext context) => AlertDialog(
        icon: const Icon(Icons.check_circle, color: Colors.green, size: 52),
        title: const Text('Sale completed'),
        content: SizedBox(
          width: 370,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(sale.receiptNumber),
              const SizedBox(height: AppSpacing.lg),
              _TotalRow(label: 'Total', amount: sale.totalMinor),
              _TotalRow(label: 'Cash', amount: sale.amountPaidMinor),
              _TotalRow(
                label: 'Change due',
                amount: sale.changeMinor,
                prominent: true,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              context.go('/sales/${sale.id}');
            },
            child: const Text('View receipt'),
          ),
          FilledButton(
            autofocus: true,
            onPressed: () => Navigator.pop(context),
            child: const Text('New sale'),
          ),
        ],
      );
}
