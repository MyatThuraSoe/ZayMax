import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../domain/entities/delivery_entities.dart';
import '../providers/delivery_providers.dart';

class DeliveryDetailPage extends ConsumerWidget {
  const DeliveryDetailPage({required this.deliveryId, super.key});
  final String deliveryId;

  Future<void> _setStatus(
    BuildContext context,
    WidgetRef ref,
    DeliveryStatus status,
  ) async {
    final result =
        await ref.read(deliveryActionsProvider).setStatus(deliveryId, status);
    if (!context.mounted) return;
    result.fold(
      (failure) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failure.message)),
      ),
      (_) => ref.invalidate(deliveryNoteProvider(deliveryId)),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final note = ref.watch(deliveryNoteProvider(deliveryId));
    return note.when(
      loading: () => const ZxLoading(),
      error: (error, _) => ZxEmptyState(
        title: 'Could not load delivery',
        message: '$error',
      ),
      data: (value) {
        if (value == null) {
          return const ZxEmptyState(
            title: 'Delivery not found',
            message: 'The delivery does not exist in this business.',
          );
        }
        final status = DeliveryStatus.fromCode(value.summary.status);
        return ListView(
          children: [
            PageHeader(
              title: value.summary.deliveryNumber,
              subtitle: 'Order ${value.summary.orderNumber} · ${status.label}',
              action: Wrap(
                spacing: AppSpacing.sm,
                children: [
                  if (status == DeliveryStatus.pending)
                    FilledButton(
                      onPressed: () =>
                          _setStatus(context, ref, DeliveryStatus.dispatched),
                      child: const Text('Mark dispatched'),
                    ),
                  if (status == DeliveryStatus.dispatched) ...[
                    FilledButton(
                      onPressed: () =>
                          _setStatus(context, ref, DeliveryStatus.delivered),
                      child: const Text('Mark delivered'),
                    ),
                    TextButton(
                      onPressed: () =>
                          _setStatus(context, ref, DeliveryStatus.failed),
                      child: const Text('Mark failed'),
                    ),
                  ],
                  if (status == DeliveryStatus.failed)
                    FilledButton.icon(
                      onPressed: () =>
                          _setStatus(context, ref, DeliveryStatus.dispatched),
                      icon: const Icon(Icons.replay),
                      label: const Text('Dispatch again'),
                    ),
                ],
              ),
            ),
            if (status == DeliveryStatus.failed) ...[
              const SizedBox(height: AppSpacing.md),
              ZxCard(
                child: Row(
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      color: Theme.of(context).colorScheme.error,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    const Expanded(
                      child: Text(
                        'The last attempt failed. Dispatch again to retry, '
                        'or cancel the order from the order page.',
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            ZxCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value.businessName,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  Text(value.branchName),
                  const Divider(height: AppSpacing.xl),
                  Text('To: ${value.summary.recipientName}'),
                  Text(value.summary.recipientPhone),
                  Text(value.summary.deliveryAddress),
                  if (value.summary.courierName != null)
                    Text('Courier: ${value.summary.courierName}'),
                  if (value.summary.trackingReference != null)
                    Text('Tracking: ${value.summary.trackingReference}'),
                  const Divider(height: AppSpacing.xl),
                  for (final line in value.lines)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text(
                        '${line.quantity} × ${line.name}  (${line.sku})',
                      ),
                    ),
                  const Divider(height: AppSpacing.xl),
                  Text('Order total: ${Money(value.orderTotalMinor).format()}'),
                  Text(
                    'Collect on delivery: '
                    '${Money(value.balanceDueMinor).format()}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  if (value.summary.feeMinor > 0)
                    Text(
                      'Delivery fee: ${Money(value.summary.feeMinor).format()}',
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
