import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../settings/domain/entities/organization_settings_entities.dart';
import '../../../settings/presentation/providers/organization_settings_providers.dart';
import '../../../settings/presentation/providers/shop_info_providers.dart';
import '../../../pricing/presentation/providers/price_list_providers.dart';
import '../../../promotions/domain/entities/promotion_entities.dart';
import '../../../shifts/presentation/providers/shift_providers.dart';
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
  final _searchFocus = FocusNode();

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final products = ref.watch(posProductsProvider);
    final cart = ref.watch(posCartProvider);
    final pricing = ref.watch(posCartPricingProvider);
    final priceLists = ref.watch(priceListsProvider).value ?? const [];
    final selectedPriceListId = ref.watch(effectivePosPriceListIdProvider);
    final shopInfo = ref.watch(shopInfoProvider);
    final session = ref.watch(sessionControllerProvider);
    final settings = ref.watch(organizationSettingsProvider).value ??
        OrganizationSettings.defaults;
    final openShift = ref.watch(openShiftProvider).value;
    final cashEnabled = !settings.requireOpenShiftForCash || openShift != null;
    final wide = MediaQuery.sizeOf(context).width >= 1250;
    final productPanel = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: l10n.posTitle,
          subtitle: l10n.posSubtitle,
          action: OutlinedButton.icon(
            onPressed: () => context.go('/sales'),
            icon: const Icon(Icons.receipt_long_outlined),
            label: Text(l10n.salesHistory),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        TextField(
          controller: _search,
          focusNode: _searchFocus,
          autofocus: true,
          onChanged: ref.read(posSearchProvider.notifier).setQuery,
          onSubmitted: (_) => _addExactBarcodeMatch(),
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            hintText: l10n.posSearchHint,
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
        Row(
          children: [
            const Icon(Icons.sell_outlined, size: 20),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: DropdownButton<String?>(
                isExpanded: true,
                value: priceLists.any((list) => list.id == selectedPriceListId)
                    ? selectedPriceListId
                    : null,
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Base prices'),
                  ),
                  for (final list in priceLists)
                    DropdownMenuItem<String?>(
                      value: list.id,
                      child: Text(
                        list.isActive ? '${list.name} (active)' : list.name,
                      ),
                    ),
                ],
                onChanged: _changePriceList,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Expanded(
          child: products.when(
            loading: () => const ZxLoading(),
            error: (error, _) => ZxEmptyState(
              title: l10n.productsLoadError,
              message: '$error',
              icon: Icons.error_outline,
            ),
            data: (rows) => rows.isEmpty
                ? ZxEmptyState(
                    title: l10n.noProductsFound,
                    message: l10n.noProductsFoundHint,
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
    final cartPanel = Column(
      children: [
        if (!cashEnabled)
          Card(
            child: ListTile(
              leading: const Icon(Icons.info_outline),
              title: const Text('Open a shift to accept cash payments.'),
              trailing: TextButton(
                onPressed: () => context.go('/shift'),
                child: const Text('Manage shift'),
              ),
            ),
          ),
        Expanded(
          child: _CartPanel(
            cart: cart,
            pricing: pricing,
            canCheckout: shopInfo.hasValue,
            pricingError: shopInfo.hasError
                ? 'Shop pricing could not be loaded: ${shopInfo.error}'
                : null,
            canDiscount: session.can(ZxPermission.applyDiscounts.code),
            onCustomer: _chooseCustomer,
            onDiscount: _setDiscount,
            onCheckout: _checkout,
            onHold: _holdCart,
            onHeldCarts: _showHeldCarts,
            promotionsByVariant: pricing.promotionsByVariant,
          ),
        ),
      ],
    );

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.f2): _focusSearch,
        const SingleActivator(LogicalKeyboardKey.f4): _holdCart,
        const SingleActivator(LogicalKeyboardKey.f9): _checkout,
        const SingleActivator(LogicalKeyboardKey.escape): _clearSearch,
        const SingleActivator(LogicalKeyboardKey.keyK, control: true):
            _focusSearch,
        const SingleActivator(LogicalKeyboardKey.slash): _showShortcutsDialog,
      },
      child: wide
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
            ),
    );
  }

  void _clearSearch() {
    _search.clear();
    ref.read(posSearchProvider.notifier).clear();
    _searchFocus.requestFocus();
  }

  void _focusSearch() => _searchFocus.requestFocus();

  void _showShortcutsDialog() {
    final shortcutsL10n = AppLocalizations.of(context)!;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(shortcutsL10n.posShortcutsTitle),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ShortcutRow(shortcutsL10n.posShortcutF2, shortcutsL10n.posShortcutF2Desc),
              _ShortcutRow(shortcutsL10n.posShortcutF4, shortcutsL10n.posShortcutF4Desc),
              _ShortcutRow(shortcutsL10n.posShortcutF9, shortcutsL10n.posShortcutF9Desc),
              _ShortcutRow(shortcutsL10n.posShortcutEsc, shortcutsL10n.posShortcutEscDesc),
              _ShortcutRow(shortcutsL10n.posShortcutQuestion, shortcutsL10n.posShortcutQuestionDesc),
              _ShortcutRow(shortcutsL10n.posShortcutEnter, shortcutsL10n.posShortcutEnterDesc),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(shortcutsL10n.close),
          ),
        ],
      ),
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
    final result = ref.read(posCartProvider.notifier).addProduct(
          product,
          priceListId: ref.read(effectivePosPriceListIdProvider),
        );
    result.fold(
      (failure) => _message(failure.message),
      (_) {},
    );
  }

  Future<void> _changePriceList(String? priceListId) async {
    final currentId = ref.read(effectivePosPriceListIdProvider);
    if (priceListId == currentId) return;
    final cartState = ref.read(posCartProvider);
    final orgId = ref.read(sessionControllerProvider).business?.id;
    if (orgId == null) return;
    if (cartState.lines.isNotEmpty) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Switch price list?'),
          content: const Text(
            'Switching the price list will reprice every item in the current cart.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Reprice cart'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    var prices = const <String, int>{};
    if (priceListId != null) {
      final detail =
          await ref.read(priceListRepositoryProvider).priceListDetail(
                organizationId: orgId,
                priceListId: priceListId,
              );
      prices = {
        if (detail != null)
          for (final item in detail.items) item.variantId: item.priceMinor,
      };
    }
    if (!mounted) return;
    ref.read(posPriceListSelectionProvider.notifier).select(priceListId);
    ref.read(posCartProvider.notifier).applyPriceList(priceListId, prices);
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
    final session = ref.read(sessionControllerProvider);
    final settings = ref.read(organizationSettingsProvider).value ??
        OrganizationSettings.defaults;
    final isOwner = await ref.read(currentMembershipIsOwnerProvider.future);
    if (!mounted) return;
    final capBasisPoints = isOwner
        ? 10000
        : session.can(ZxPermission.manageShifts.code)
            ? settings.discountMaxPercentManagerBp
            : settings.discountMaxPercentCashierBp;
    final discount = await showDialog<SaleDiscountDraft?>(
      context: context,
      builder: (_) => _DiscountDialog(
        subtotalMinor: ref.read(posCartProvider).subtotalMinor,
        maxDiscountBasisPoints: capBasisPoints,
      ),
    );
    if (discount != null) {
      ref.read(posCartProvider.notifier).setDiscount(discount);
    }
  }

  Future<void> _holdCart() async {
    if (ref.read(posCartProvider).lines.isEmpty) return;
    final label = await showDialog<String>(
      context: context,
      builder: (_) => const _HoldCartDialog(),
    );
    if (label == null) return;
    try {
      await ref.read(posCartProvider.notifier).holdCurrent(label: label);
      if (mounted) _message('Sale held for later.');
    } on StateError catch (error) {
      if (mounted) _message(error.message);
    } on Exception catch (error) {
      if (mounted) _message('Could not hold the sale: $error');
    }
  }

  Future<void> _showHeldCarts() async {
    final cartId = await showDialog<String>(
      context: context,
      builder: (_) => const _HeldCartsDialog(),
    );
    if (cartId == null) return;
    try {
      await ref.read(posCartProvider.notifier).restoreHeld(cartId);
    } on StateError catch (error) {
      if (mounted) _message(error.message);
    } on Exception catch (error) {
      if (mounted) _message('Could not restore the held sale: $error');
    }
  }

  bool get _cashPaymentsEnabled {
    final settings = ref.read(organizationSettingsProvider).value ??
        OrganizationSettings.defaults;
    return !settings.requireOpenShiftForCash ||
        ref.read(openShiftProvider).value != null;
  }

  Future<void> _checkout() async {
    final cart = ref.read(posCartProvider);
    final pricing = ref.read(posCartPricingProvider);
    if (cart.lines.isEmpty) {
      _message('Add at least one product to the cart.');
      return;
    }
    final creditAvailableMinor = cart.customer == null
        ? 0
        : cart.customer!.creditLimitMinor - cart.customer!.balanceMinor;
    final payments = await showDialog<List<SalePaymentDraft>>(
      context: context,
      builder: (_) => PosCheckoutDialog(
        totalMinor: pricing.totalMinor,
        creditAvailableMinor:
            creditAvailableMinor > 0 ? creditAvailableMinor : 0,
        cashEnabled: _cashPaymentsEnabled,
      ),
    );
    if (payments == null) return;
    final tendered = payments.fold<int>(
      0,
      (sum, payment) => sum + payment.amountMinor,
    );
    final result = await ref.read(salesActionsProvider).checkoutCash(
          tenderedMinor: tendered,
          payments: payments,
        );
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
    required this.pricing,
    required this.canCheckout,
    required this.canDiscount,
    this.pricingError,
    required this.onCustomer,
    required this.onDiscount,
    required this.onCheckout,
    required this.onHold,
    required this.onHeldCarts,
    this.promotionsByVariant = const {},
  });

  final PosCartState cart;
  final PosCartPricing pricing;
  final bool canCheckout;
  final bool canDiscount;
  final String? pricingError;
  final VoidCallback onCustomer;
  final VoidCallback onDiscount;
  final VoidCallback onCheckout;
  final VoidCallback onHold;
  final VoidCallback onHeldCarts;
  final Map<String, PromotionApplication> promotionsByVariant;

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
                  IconButton(
                    tooltip: 'Held carts',
                    onPressed: onHeldCarts,
                    icon: const Icon(Icons.pause_circle_outline),
                  ),
                  IconButton(
                    tooltip: 'Hold current sale',
                    onPressed: cart.lines.isEmpty ? null : onHold,
                    icon: const Icon(Icons.save_outlined),
                  ),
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
                        return _CartLineTile(
                          line: line,
                          promotion:
                              promotionsByVariant[line.product.variantId],
                        );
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
                  if (pricing.discountMinor > 0)
                    _TotalRow(
                      label: 'Discount',
                      amount: -pricing.discountMinor,
                    ),
                  if (pricing.promoSavingsMinor > 0)
                    _TotalRow(
                      label: 'Promo savings',
                      amount: -pricing.promoSavingsMinor,
                    ),
                  if (pricing.taxMinor > 0)
                    _TotalRow(label: 'Tax', amount: pricing.taxMinor),
                  const Divider(),
                  _TotalRow(
                    label: 'Total',
                    amount: pricing.totalMinor,
                    prominent: true,
                  ),
                  if (pricingError != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: Text(
                        pricingError!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  const SizedBox(height: AppSpacing.md),
                  FilledButton.icon(
                    onPressed:
                        cart.lines.isEmpty || !canCheckout ? null : onCheckout,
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
  const _CartLineTile({required this.line, this.promotion});
  final PosCartLine line;
  final PromotionApplication? promotion;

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
                if (promotion != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Wrap(
                      spacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Chip(
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          label: Text(promotion!.promotionName),
                          avatar: const Icon(Icons.local_offer, size: 14),
                        ),
                        Text(
                          '-${Money(promotion!.savingMinor).format()}',
                          style: TextStyle(
                            fontSize: 12,
                            color: Theme.of(context).colorScheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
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

class _HoldCartDialog extends StatefulWidget {
  const _HoldCartDialog();

  @override
  State<_HoldCartDialog> createState() => _HoldCartDialogState();
}

class _HoldCartDialogState extends State<_HoldCartDialog> {
  final _label = TextEditingController();

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Hold sale'),
        content: TextField(
          controller: _label,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Cart label'),
          onSubmitted: (_) => _submit(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(onPressed: _submit, child: const Text('Hold sale')),
        ],
      );

  void _submit() {
    final label = _label.text.trim();
    if (label.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a label for this sale.')),
      );
      return;
    }
    Navigator.pop(context, label);
  }
}

class _HeldCartsDialog extends ConsumerWidget {
  const _HeldCartsDialog();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final heldCarts = ref.watch(heldPosCartsProvider);
    return AlertDialog(
      title: const Text('Held carts'),
      content: SizedBox(
        width: 480,
        height: 420,
        child: heldCarts.when(
          loading: () => const ZxLoading(),
          error: (error, _) => ZxEmptyState(
            title: 'Could not load held carts',
            message: '$error',
          ),
          data: (carts) => carts.isEmpty
              ? const ZxEmptyState(
                  title: 'No held carts',
                  message: 'Hold a sale to return to it later.',
                  icon: Icons.pause_circle_outline,
                )
              : ListView.separated(
                  itemCount: carts.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final cart = carts[index];
                    return ListTile(
                      title: Text(cart.label),
                      subtitle: Text(
                        '${cart.lines.length} items · ${Money(cart.totalMinor).format()} · ${cart.createdAt.toLocal()}',
                      ),
                      onTap: () => Navigator.pop(context, cart.id),
                      trailing: IconButton(
                        tooltip: 'Delete held cart',
                        onPressed: () async {
                          try {
                            await ref
                                .read(posCartProvider.notifier)
                                .deleteHeld(cart.id);
                          } on StateError catch (error) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(error.message)),
                              );
                            }
                          } on Exception catch (error) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Could not delete held cart: $error',
                                  ),
                                ),
                              );
                            }
                          }
                        },
                        icon: const Icon(Icons.delete_outline),
                      ),
                    );
                  },
                ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }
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
                            subtitle: Text(
                              [
                                if (customer.phone != null) customer.phone!,
                                'Balance: ${Money(customer.balanceMinor).format()}',
                                customer.creditLimitMinor > 0
                                    ? 'Available credit: ${Money(customer.creditLimitMinor - customer.balanceMinor > 0 ? customer.creditLimitMinor - customer.balanceMinor : 0).format()}'
                                    : 'Account credit disabled',
                              ].join(' · '),
                            ),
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
  const _DiscountDialog({
    required this.subtotalMinor,
    required this.maxDiscountBasisPoints,
  });
  final int subtotalMinor;
  final int maxDiscountBasisPoints;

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
      final discountMinor = SaleRules.discountAmount(
        subtotalMinor: widget.subtotalMinor,
        discount: draft,
      );
      final discountBasisPoints =
          (discountMinor * 10000 + widget.subtotalMinor - 1) ~/
              widget.subtotalMinor;
      if (discountBasisPoints > widget.maxDiscountBasisPoints) {
        final limit = widget.maxDiscountBasisPoints / 100;
        setState(
          () => _error =
              'Discount exceeds the ${limit.toStringAsFixed(limit.truncateToDouble() == limit ? 0 : 1)}% limit.',
        );
        return;
      }
      Navigator.pop(context, draft);
    } on ArgumentError catch (error) {
      setState(() => _error = error.message.toString());
    }
  }
}

class PosCheckoutDialog extends StatefulWidget {
  const PosCheckoutDialog({
    super.key,
    required this.totalMinor,
    this.creditAvailableMinor = 0,
    this.cashEnabled = true,
  });

  final int totalMinor;
  final int creditAvailableMinor;
  final bool cashEnabled;

  @override
  State<PosCheckoutDialog> createState() => _PosCheckoutDialogState();
}

class _PosCheckoutDialogState extends State<PosCheckoutDialog> {
  late final List<_TenderInput> _tenders;
  var _chargeRemainderToAccount = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tenders = [
      _TenderInput(
        widget.cashEnabled ? SalePaymentMethod.cash : SalePaymentMethod.card,
      ),
    ];
    _tenders.first.amount.text = widget.totalMinor.toString();
  }

  @override
  void dispose() {
    for (final tender in _tenders) {
      tender.amount.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final totalTendered = _tenders.fold<int>(
      0,
      (sum, tender) => sum + (_parseTenderAmount(tender.amount.text) ?? 0),
    );
    final cashTendered = _tenders
        .where((tender) => tender.method == SalePaymentMethod.cash)
        .fold<int>(
          0,
          (sum, tender) => sum + (_parseTenderAmount(tender.amount.text) ?? 0),
        );
    final nonCashTendered = totalTendered - cashTendered;
    final cashNeeded = widget.totalMinor > nonCashTendered
        ? widget.totalMinor - nonCashTendered
        : 0;
    final change = cashTendered > cashNeeded ? cashTendered - cashNeeded : 0;
    return AlertDialog(
      title: const Text('Complete sale'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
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
              for (var index = 0; index < _tenders.length; index++)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<SalePaymentMethod>(
                          key: ObjectKey(_tenders[index]),
                          isExpanded: true,
                          initialValue: _tenders[index].method,
                          decoration:
                              const InputDecoration(labelText: 'Method'),
                          items: [
                            for (final method in SalePaymentMethod.values)
                              if (method != SalePaymentMethod.cash ||
                                  widget.cashEnabled)
                                DropdownMenuItem(
                                  value: method,
                                  child: Text(
                                    method.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                          ],
                          onChanged: (method) {
                            if (method != null) {
                              setState(() {
                                _tenders[index].method = method;
                                _error = null;
                              });
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: TextField(
                          controller: _tenders[index].amount,
                          autofocus: index == 0,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => setState(() => _error = null),
                          decoration: const InputDecoration(
                            labelText: 'Amount (MMK)',
                          ),
                        ),
                      ),
                      if (_tenders.length > 1)
                        IconButton(
                          tooltip: 'Remove payment',
                          onPressed: () => setState(() {
                            _tenders.removeAt(index).amount.dispose();
                            _error = null;
                          }),
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                    ],
                  ),
                ),
              if (widget.creditAvailableMinor > 0)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _chargeRemainderToAccount,
                  onChanged: (value) => setState(() {
                    _chargeRemainderToAccount = value ?? false;
                    _error = null;
                  }),
                  title: const Text(
                    'Charge remaining balance to customer account',
                  ),
                  subtitle: Text(
                    'Available credit: ${Money(widget.creditAvailableMinor).format()}',
                  ),
                  controlAffinity: ListTileControlAffinity.leading,
                ),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton(
                    onPressed: widget.cashEnabled
                        ? () => _setCashAmount(exact: true)
                        : null,
                    child: const Text('Exact'),
                  ),
                  OutlinedButton(
                    onPressed: () => _setCashAmount(increment: 1000),
                    child: const Text('+1,000'),
                  ),
                  OutlinedButton(
                    onPressed: () => _setCashAmount(increment: 5000),
                    child: const Text('+5,000'),
                  ),
                  OutlinedButton(
                    onPressed: () => _setCashAmount(increment: 10000),
                    child: const Text('+10,000'),
                  ),
                  OutlinedButton(
                    onPressed: () => _enterCashKey('1'),
                    child: const Text('1'),
                  ),
                  OutlinedButton(
                    onPressed: () => _enterCashKey('2'),
                    child: const Text('2'),
                  ),
                  OutlinedButton(
                    onPressed: () => _enterCashKey('3'),
                    child: const Text('3'),
                  ),
                  OutlinedButton(
                    onPressed: () => _enterCashKey('4'),
                    child: const Text('4'),
                  ),
                  OutlinedButton(
                    onPressed: () => _enterCashKey('5'),
                    child: const Text('5'),
                  ),
                  OutlinedButton(
                    onPressed: () => _enterCashKey('6'),
                    child: const Text('6'),
                  ),
                  OutlinedButton(
                    onPressed: () => _enterCashKey('7'),
                    child: const Text('7'),
                  ),
                  OutlinedButton(
                    onPressed: () => _enterCashKey('8'),
                    child: const Text('8'),
                  ),
                  OutlinedButton(
                    onPressed: () => _enterCashKey('9'),
                    child: const Text('9'),
                  ),
                  OutlinedButton(
                    onPressed: () => _enterCashKey('0'),
                    child: const Text('0'),
                  ),
                  OutlinedButton(
                    onPressed: () => _enterCashKey('backspace'),
                    child: const Icon(Icons.backspace_outlined),
                  ),
                  TextButton.icon(
                    onPressed: () => setState(
                      () => _tenders.add(_TenderInput(SalePaymentMethod.card)),
                    ),
                    icon: const Icon(Icons.add),
                    label: const Text('Add payment method'),
                  ),
                ],
              ),
              if (_error != null)
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              const SizedBox(height: AppSpacing.md),
              _TotalRow(label: 'Tendered', amount: totalTendered),
              _TotalRow(label: 'Cash change due', amount: change),
              if (_chargeRemainderToAccount &&
                  totalTendered < widget.totalMinor)
                _TotalRow(
                  label: 'On account',
                  amount: widget.totalMinor - totalTendered,
                ),
            ],
          ),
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

  void _enterCashKey(String key) {
    if (!widget.cashEnabled) return;
    var cashIndex = _tenders.indexWhere(
      (tender) => tender.method == SalePaymentMethod.cash,
    );
    if (cashIndex < 0) {
      _tenders.add(_TenderInput(SalePaymentMethod.cash));
      cashIndex = _tenders.length - 1;
    }
    final controller = _tenders[cashIndex].amount;
    final current = _parseTenderAmount(controller.text)?.toString() ?? '';
    final updated = key == 'backspace'
        ? current.isEmpty
            ? ''
            : current.substring(0, current.length - 1)
        : '$current$key';
    controller
      ..text = updated
      ..selection = TextSelection.collapsed(offset: updated.length);
    setState(() => _error = null);
  }

  void _setCashAmount({int? increment, bool exact = false}) {
    if (!widget.cashEnabled) return;
    if (exact) {
      final nonCashTendered = _tenders
          .where((tender) => tender.method != SalePaymentMethod.cash)
          .fold<int>(
            0,
            (sum, tender) =>
                sum + (_parseTenderAmount(tender.amount.text) ?? 0),
          );
      for (var index = _tenders.length - 1; index >= 0; index--) {
        if (_tenders[index].method == SalePaymentMethod.cash) {
          _tenders.removeAt(index).amount.dispose();
        }
      }
      final cashNeeded = widget.totalMinor > nonCashTendered
          ? widget.totalMinor - nonCashTendered
          : 0;
      if (cashNeeded > 0) {
        _tenders.add(
          _TenderInput(SalePaymentMethod.cash)..amount.text = '$cashNeeded',
        );
      }
    } else {
      var cashIndex = _tenders.indexWhere(
        (tender) => tender.method == SalePaymentMethod.cash,
      );
      if (cashIndex < 0) {
        _tenders.add(_TenderInput(SalePaymentMethod.cash));
        cashIndex = _tenders.length - 1;
      }
      final cash = _tenders[cashIndex].amount;
      final current = _parseTenderAmount(cash.text) ?? 0;
      cash
        ..text = '${current + increment!}'
        ..selection = TextSelection.collapsed(offset: cash.text.length);
    }
    setState(() => _error = null);
  }

  void _submit() {
    final payments = <SalePaymentDraft>[];
    for (final tender in _tenders) {
      final amount = _parseTenderAmount(tender.amount.text);
      if (amount == null) {
        setState(() => _error = 'Enter a valid non-negative payment amount.');
        return;
      }
      if (amount > 0) {
        payments.add(
          SalePaymentDraft(paymentMethod: tender.method, amountMinor: amount),
        );
      }
    }
    if (payments.isEmpty && !_chargeRemainderToAccount) {
      setState(
        () => _error = 'Enter a payment or choose to charge the account.',
      );
      return;
    }
    final totalTendered = payments.fold<int>(
      0,
      (sum, payment) => sum + payment.amountMinor,
    );
    final nonCashTendered = payments
        .where((payment) => payment.paymentMethod != SalePaymentMethod.cash)
        .fold<int>(0, (sum, payment) => sum + payment.amountMinor);
    final unpaidMinor = widget.totalMinor > totalTendered
        ? widget.totalMinor - totalTendered
        : 0;
    if (unpaidMinor > 0 && !_chargeRemainderToAccount) {
      setState(
        () => _error = 'Enable account credit to leave a balance unpaid.',
      );
      return;
    }
    if (unpaidMinor > widget.creditAvailableMinor) {
      setState(
        () => _error = 'The remaining balance exceeds available credit.',
      );
      return;
    }
    if (nonCashTendered > widget.totalMinor) {
      setState(() => _error = 'Non-cash payments cannot exceed the total.');
      return;
    }
    Navigator.pop(context, payments);
  }
}

int? _parseTenderAmount(String input) {
  final value = input.trim();
  if (!RegExp(r'^\d{1,3}(,\d{3})+$').hasMatch(value) &&
      !RegExp(r'^\d+$').hasMatch(value)) {
    return null;
  }
  return int.tryParse(value.replaceAll(',', ''));
}

class _TenderInput {
  _TenderInput(this.method);
  SalePaymentMethod method;
  final TextEditingController amount = TextEditingController();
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
              _TotalRow(label: 'Paid', amount: sale.amountPaidMinor),
              if (sale.totalMinor > sale.amountPaidMinor)
                _TotalRow(
                  label: 'On account',
                  amount: sale.totalMinor - sale.amountPaidMinor,
                ),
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

class _ShortcutRow extends StatelessWidget {
  const _ShortcutRow(this.shortcutKey, this.desc);
  final String shortcutKey;
  final String desc;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            SizedBox(
              width: 64,
              child: Text(
                shortcutKey,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).colorScheme.outline,
                    ),
              ),
            ),
            Expanded(child: Text(desc)),
          ],
        ),
      );
}
