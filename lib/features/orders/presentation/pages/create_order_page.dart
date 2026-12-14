import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../customers/presentation/providers/customer_providers.dart';
import '../../domain/entities/order_entities.dart';
import '../providers/order_providers.dart';

class CreateOrderPage extends ConsumerStatefulWidget {
  const CreateOrderPage({super.key});
  @override
  ConsumerState<CreateOrderPage> createState() => _CreateOrderPageState();
}

class _CreateOrderPageState extends ConsumerState<CreateOrderPage> {
  final _recipient = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _fee = TextEditingController(text: '0');
  final _discount = TextEditingController(text: '0');
  final _note = TextEditingController();
  var _saving = false;

  @override
  void dispose() {
    for (final controller in [
      _recipient,
      _phone,
      _address,
      _fee,
      _discount,
      _note,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final result = await ref.read(orderActionsProvider).create(
          discountMinor: int.tryParse(_discount.text) ?? 0,
          deliveryFeeMinor: int.tryParse(_fee.text) ?? 0,
          recipientName: _recipient.text,
          recipientPhone: _phone.text,
          deliveryAddress: _address.text,
          note: _note.text,
        );
    if (!mounted) return;
    setState(() => _saving = false);
    result.fold(
      (failure) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failure.message)),
      ),
      (id) => context.go('/orders/$id'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final products = ref.watch(orderProductsProvider);
    final customers = ref.watch(customersProvider).value ?? const [];
    final cart = ref.watch(orderCartProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PageHeader(
          title: 'New order',
          subtitle:
              'Record an offline order. Stock is reserved when confirmed.',
        ),
        const SizedBox(height: AppSpacing.lg),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 3,
                child: Column(
                  children: [
                    ZxSearchField(
                      hint: 'Search products by name or SKU',
                      onChanged:
                          ref.read(orderSearchProvider.notifier).setQuery,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Expanded(
                      child: products.when(
                        loading: () => const ZxLoading(),
                        error: (error, _) => Center(child: Text('$error')),
                        data: (rows) => ListView.builder(
                          itemCount: rows.length,
                          itemBuilder: (_, index) {
                            final item = rows[index];
                            return ListTile(
                              title: Text(item.name),
                              subtitle: Text(
                                '${item.sku} · ${item.quantityOnHand} available',
                              ),
                              trailing: Text(Money(item.priceMinor).format()),
                              enabled: item.quantityOnHand > 0,
                              onTap: () => ref
                                  .read(orderCartProvider.notifier)
                                  .add(item),
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const VerticalDivider(width: AppSpacing.xxl),
              Expanded(
                flex: 2,
                child: ListView(
                  children: [
                    DropdownButtonFormField<OrderSource>(
                      initialValue: cart.source,
                      decoration:
                          const InputDecoration(labelText: 'Order source'),
                      items: [
                        for (final source in OrderSource.values)
                          DropdownMenuItem(
                            value: source,
                            child: Text(source.label),
                          ),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          ref.read(orderCartProvider.notifier).source(value);
                        }
                      },
                    ),
                    const SizedBox(height: AppSpacing.md),
                    DropdownButtonFormField<String?>(
                      initialValue: cart.customer?.id,
                      decoration: const InputDecoration(labelText: 'Customer'),
                      items: [
                        const DropdownMenuItem(
                          value: null,
                          child: Text('No customer'),
                        ),
                        for (final customer in customers)
                          DropdownMenuItem(
                            value: customer.id,
                            child: Text(customer.name),
                          ),
                      ],
                      onChanged: (id) {
                        if (id != null) {
                          ref.read(orderCartProvider.notifier).customer(
                                customers.firstWhere(
                                  (customer) => customer.id == id,
                                ),
                              );
                        }
                      },
                    ),
                    const SizedBox(height: AppSpacing.md),
                    for (final line in cart.lines)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(line.product.name),
                        subtitle: Text(
                          '${line.quantity} × ${Money(line.product.priceMinor).format()}',
                        ),
                        trailing: SizedBox(
                          width: 90,
                          child: TextFormField(
                            initialValue: '${line.quantity}',
                            keyboardType: TextInputType.number,
                            onChanged: (value) =>
                                ref.read(orderCartProvider.notifier).quantity(
                                      line.product.variantId,
                                      int.tryParse(value) ?? line.quantity,
                                    ),
                          ),
                        ),
                      ),
                    const Divider(),
                    ZxTextField(
                      controller: _recipient,
                      label: 'Recipient name',
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    ZxTextField(controller: _phone, label: 'Recipient phone'),
                    const SizedBox(height: AppSpacing.sm),
                    ZxTextField(
                      controller: _address,
                      label: 'Delivery address',
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: [
                        Expanded(
                          child: ZxTextField(
                            controller: _discount,
                            label: 'Discount (Ks)',
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: ZxTextField(
                            controller: _fee,
                            label: 'Delivery fee (Ks)',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    ZxTextField(controller: _note, label: 'Note'),
                    const SizedBox(height: AppSpacing.lg),
                    Text('Items: ${Money(cart.subtotalMinor).format()}'),
                    const SizedBox(height: AppSpacing.md),
                    FilledButton(
                      onPressed: _saving || cart.lines.isEmpty ? null : _save,
                      child: Text(_saving ? 'Saving...' : 'Save draft order'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
