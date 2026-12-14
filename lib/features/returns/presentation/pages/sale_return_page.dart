import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../domain/entities/sale_return_entities.dart';
import '../providers/sale_return_providers.dart';

class SaleReturnPage extends ConsumerStatefulWidget {
  const SaleReturnPage({required this.saleId, super.key});
  final String saleId;

  @override
  ConsumerState<SaleReturnPage> createState() => _SaleReturnPageState();
}

class _SaleReturnPageState extends ConsumerState<SaleReturnPage> {
  final _reasonController = TextEditingController();
  final Map<String, int> _quantities = {};
  final Map<String, bool> _restock = {};
  bool _saving = false;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sale = ref.watch(returnableSaleProvider(widget.saleId));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Return items',
          subtitle: 'Refund and optionally restock returned goods.',
          action: OutlinedButton.icon(
            onPressed: () => context.go('/sales/${widget.saleId}'),
            icon: const Icon(Icons.arrow_back),
            label: const Text('Back to receipt'),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Expanded(
          child: sale.when(
            loading: () => const ZxLoading(),
            error: (error, _) => ZxEmptyState(
              title: 'Could not load sale',
              message: '$error',
              icon: Icons.error_outline,
            ),
            data: (data) {
              if (data == null) {
                return const ZxEmptyState(
                  title: 'Sale not found',
                  message: 'This sale does not belong to the active business.',
                  icon: Icons.receipt_long_outlined,
                );
              }
              final returnable = data.lines
                  .where((line) => line.availableQuantity > 0)
                  .toList();
              if (returnable.isEmpty) {
                return const ZxEmptyState(
                  title: 'Nothing left to return',
                  message: 'All items on this sale have already been returned.',
                  icon: Icons.check_circle_outline,
                );
              }
              return ListView(
                children: [
                  ZxCard(
                    child: Column(
                      children: [
                        for (final line in returnable)
                          _ReturnLineTile(
                            line: line,
                            quantity: _quantities[line.saleItemId] ?? 0,
                            restock: _restock[line.saleItemId] ?? true,
                            onQuantity: (value) => setState(
                              () => _quantities[line.saleItemId] = value,
                            ),
                            onRestock: (value) => setState(
                              () => _restock[line.saleItemId] = value,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  ZxTextField(
                    controller: _reasonController,
                    label: 'Return reason',
                  ),
                  const SizedBox(height: AppSpacing.md),
                  FilledButton.icon(
                    onPressed: _saving ? null : () => _submit(returnable),
                    icon: const Icon(Icons.assignment_return_outlined),
                    label: Text(_saving ? 'Processing...' : 'Complete return'),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Future<void> _submit(List<ReturnableSaleLine> lines) async {
    final drafts = <SaleReturnLineDraft>[];
    for (final line in lines) {
      final quantity = _quantities[line.saleItemId] ?? 0;
      if (quantity <= 0) continue;
      if (quantity > line.availableQuantity) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Too many ${line.displayName} to return.'),
          ),
        );
        return;
      }
      drafts.add(
        SaleReturnLineDraft(
          saleItemId: line.saleItemId,
          quantity: quantity,
          restockable: _restock[line.saleItemId] ?? true,
        ),
      );
    }
    if (drafts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select at least one item to return.')),
      );
      return;
    }
    setState(() => _saving = true);
    final result = await ref.read(saleReturnActionsProvider).complete(
          saleId: widget.saleId,
          lines: drafts,
          reason: _reasonController.text,
        );
    if (!mounted) return;
    setState(() => _saving = false);
    result.fold(
      (failure) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failure.message)),
      ),
      (completed) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Refunded ${Money(completed.refundMinor).format()} '
              '(${completed.returnNumber}).',
            ),
          ),
        );
        context.go('/sales/${widget.saleId}');
      },
    );
  }
}

class _ReturnLineTile extends StatelessWidget {
  const _ReturnLineTile({
    required this.line,
    required this.quantity,
    required this.restock,
    required this.onQuantity,
    required this.onRestock,
  });

  final ReturnableSaleLine line;
  final int quantity;
  final bool restock;
  final ValueChanged<int> onQuantity;
  final ValueChanged<bool> onRestock;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(line.displayName),
                Text(
                  '${line.availableQuantity} returnable · '
                  '${Money(line.unitPriceMinor).format()} each',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          SizedBox(
            width: 64,
            child: TextFormField(
              initialValue: '$quantity',
              textAlign: TextAlign.center,
              keyboardType: TextInputType.number,
              decoration:
                  const InputDecoration(isDense: true, labelText: 'Qty'),
              onChanged: (value) => onQuantity(int.tryParse(value) ?? 0),
            ),
          ),
          const SizedBox(width: 8),
          Column(
            children: [
              const Text('Restock'),
              Switch(value: restock, onChanged: onRestock),
            ],
          ),
        ],
      ),
    );
  }
}
