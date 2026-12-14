import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../orders/presentation/providers/order_providers.dart';
import '../../domain/entities/delivery_entities.dart';
import '../providers/delivery_providers.dart';

class CreateDeliveryPage extends ConsumerStatefulWidget {
  const CreateDeliveryPage({required this.orderId, super.key});
  final String orderId;
  @override
  ConsumerState<CreateDeliveryPage> createState() => _CreateDeliveryPageState();
}

class _CreateDeliveryPageState extends ConsumerState<CreateDeliveryPage> {
  final _recipient = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _courier = TextEditingController();
  final _tracking = TextEditingController();
  final _fee = TextEditingController(text: '0');
  final _note = TextEditingController();
  var _loaded = false;
  var _saving = false;

  @override
  void dispose() {
    for (final controller in [
      _recipient,
      _phone,
      _address,
      _courier,
      _tracking,
      _fee,
      _note,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final result = await ref.read(deliveryActionsProvider).create(
          DeliveryDraft(
            orderId: widget.orderId,
            recipientName: _recipient.text,
            recipientPhone: _phone.text,
            deliveryAddress: _address.text,
            courierName: _courier.text,
            trackingReference: _tracking.text,
            feeMinor: int.tryParse(_fee.text) ?? 0,
            note: _note.text,
          ),
        );
    if (!mounted) return;
    setState(() => _saving = false);
    result.fold(
      (failure) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failure.message)),
      ),
      (id) => context.go('/deliveries/$id'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final order = ref.watch(orderDetailProvider(widget.orderId));
    return order.when(
      loading: () => const ZxLoading(),
      error: (error, _) => ZxEmptyState(
        title: 'Could not load order',
        message: '$error',
      ),
      data: (detail) {
        if (detail == null) {
          return const ZxEmptyState(
            title: 'Order not found',
            message: 'The order does not exist in this business.',
          );
        }
        if (!_loaded) {
          _loaded = true;
          _recipient.text =
              detail.recipientName ?? detail.summary.customerName ?? '';
          _phone.text = detail.recipientPhone ?? '';
          _address.text = detail.deliveryAddress ?? '';
        }
        return ListView(
          children: [
            PageHeader(
              title: 'New delivery',
              subtitle: 'For order ${detail.summary.orderNumber}.',
            ),
            const SizedBox(height: AppSpacing.lg),
            ZxCard(
              child: Column(
                children: [
                  ZxTextField(controller: _recipient, label: 'Recipient name'),
                  const SizedBox(height: AppSpacing.md),
                  ZxTextField(controller: _phone, label: 'Recipient phone'),
                  const SizedBox(height: AppSpacing.md),
                  ZxTextField(controller: _address, label: 'Delivery address'),
                  const SizedBox(height: AppSpacing.md),
                  ZxTextField(controller: _courier, label: 'Courier'),
                  const SizedBox(height: AppSpacing.md),
                  ZxTextField(
                    controller: _tracking,
                    label: 'Tracking reference',
                  ),
                  const SizedBox(height: AppSpacing.md),
                  ZxTextField(controller: _fee, label: 'Delivery fee (Ks)'),
                  const SizedBox(height: AppSpacing.md),
                  ZxTextField(controller: _note, label: 'Note'),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.local_shipping_outlined),
                label: Text(_saving ? 'Saving...' : 'Create delivery'),
              ),
            ),
          ],
        );
      },
    );
  }
}
