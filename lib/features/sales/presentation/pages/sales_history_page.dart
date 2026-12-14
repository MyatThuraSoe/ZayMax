import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../printing/presentation/providers/printing_actions.dart';
import '../../domain/entities/sales_entities.dart';
import '../providers/sales_providers.dart';

class SalesHistoryPage extends ConsumerWidget {
  const SalesHistoryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionControllerProvider);
    final sales = ref.watch(salesHistoryProvider);
    final today =
        ref.watch(dailySalesSummaryProvider).value ?? DailySalesSummary.empty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Sales',
          subtitle:
              'Completed transactions for ${session.branch?.name ?? 'this branch'}.',
          action: session.can(ZxPermission.processSales.code)
              ? FilledButton.icon(
                  onPressed: () => context.go('/pos'),
                  icon: const Icon(Icons.point_of_sale_outlined),
                  label: const Text('Open POS'),
                )
              : null,
        ),
        const SizedBox(height: AppSpacing.lg),
        Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.md,
          children: [
            _Metric(
              label: "Today's transactions",
              value: '${today.transactionCount}',
              icon: Icons.receipt_long_outlined,
            ),
            _Metric(
              label: "Today's revenue",
              value: Money(today.revenueMinor).format(),
              icon: Icons.payments_outlined,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        Expanded(
          child: sales.when(
            loading: () => const ZxLoading(),
            error: (error, _) => ZxEmptyState(
              title: 'Could not load sales',
              message: '$error',
              icon: Icons.error_outline,
            ),
            data: (rows) => rows.isEmpty
                ? ZxEmptyState(
                    title: 'No sales yet',
                    message:
                        'Completed sales appear here with receipt numbers.',
                    icon: Icons.receipt_long_outlined,
                    action: session.can(ZxPermission.processSales.code)
                        ? FilledButton(
                            onPressed: () => context.go('/pos'),
                            child: const Text('Start selling'),
                          )
                        : null,
                  )
                : ZxCard(
                    padding: EdgeInsets.zero,
                    child: SingleChildScrollView(
                      child: SizedBox(
                        width: double.infinity,
                        child: DataTable(
                          showCheckboxColumn: false,
                          columns: const [
                            DataColumn(label: Text('Receipt')),
                            DataColumn(label: Text('Completed')),
                            DataColumn(label: Text('Customer')),
                            DataColumn(label: Text('Cashier')),
                            DataColumn(label: Text('Items'), numeric: true),
                            DataColumn(label: Text('Total'), numeric: true),
                          ],
                          rows: [
                            for (final sale in rows)
                              DataRow(
                                onSelectChanged: (_) =>
                                    context.go('/sales/${sale.id}'),
                                cells: [
                                  DataCell(Text(sale.receiptNumber)),
                                  DataCell(Text(_formatDate(sale.completedAt))),
                                  DataCell(
                                    Text(sale.customerName ?? 'Walk-in'),
                                  ),
                                  DataCell(Text(sale.cashierName)),
                                  DataCell(Text('${sale.itemQuantity}')),
                                  DataCell(
                                    Text(Money(sale.totalMinor).format()),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}

class SaleReceiptPage extends ConsumerWidget {
  const SaleReceiptPage({required this.saleId, super.key});
  final String saleId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionControllerProvider);
    final receipt = ref.watch(saleReceiptProvider(saleId));
    final canRefund = session.can(ZxPermission.refundTransactions.code);
    final receiptData = receipt.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Receipt',
          subtitle: 'Stored sale record.',
          action: Wrap(
            spacing: AppSpacing.sm,
            children: [
              OutlinedButton.icon(
                onPressed: () => context.go('/sales'),
                icon: const Icon(Icons.arrow_back),
                label: const Text('All sales'),
              ),
              if (receiptData != null)
                OutlinedButton.icon(
                  onPressed: () => _printReceipt(context, ref, receiptData),
                  icon: const Icon(Icons.print_outlined),
                  label: const Text('Print receipt'),
                ),
              if (canRefund)
                FilledButton.icon(
                  onPressed: () => context.go('/sales/$saleId/return'),
                  icon: const Icon(Icons.assignment_return_outlined),
                  label: const Text('Return items'),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Expanded(
          child: receipt.when(
            loading: () => const ZxLoading(),
            error: (error, _) => ZxEmptyState(
              title: 'Could not load the receipt',
              message: '$error',
              icon: Icons.error_outline,
            ),
            data: (data) => data == null
                ? const ZxEmptyState(
                    title: 'Sale not found',
                    message:
                        'This sale does not belong to the active business.',
                    icon: Icons.receipt_long_outlined,
                  )
                : Align(
                    alignment: Alignment.topCenter,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: ZxCard(
                        child: SingleChildScrollView(
                          child: _ReceiptBody(receipt: data),
                        ),
                      ),
                    ),
                  ),
          ),
        ),
      ],
    );
  }

  Future<void> _printReceipt(
    BuildContext context,
    WidgetRef ref,
    SaleReceipt receipt,
  ) async {
    try {
      final printed =
          await ref.read(printingActionsProvider).printReceipt(receipt);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            printed ? 'Receipt sent to printer.' : 'Printing cancelled.',
          ),
        ),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not print receipt: $error')),
      );
    }
  }
}

class _ReceiptBody extends StatelessWidget {
  const _ReceiptBody({required this.receipt});
  final SaleReceipt receipt;

  @override
  Widget build(BuildContext context) {
    final sale = receipt.sale;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Text(receipt.organizationName, style: textTheme.headlineSmall),
        ),
        Center(child: Text(receipt.branchName, style: textTheme.bodySmall)),
        const SizedBox(height: AppSpacing.md),
        _ReceiptMeta(label: 'Receipt', value: sale.receiptNumber),
        _ReceiptMeta(label: 'Date', value: _formatDate(sale.completedAt)),
        _ReceiptMeta(label: 'Cashier', value: receipt.cashierName),
        _ReceiptMeta(
          label: 'Customer',
          value: receipt.customerName ?? 'Walk-in',
        ),
        const Divider(height: AppSpacing.xl),
        for (final line in receipt.lines)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(line.displayName),
                      Text(
                        '${line.quantity} × ${Money(line.unitPriceMinor).format()} · ${line.sku}',
                        style: textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Text(Money(line.lineTotalMinor).format()),
              ],
            ),
          ),
        const Divider(height: AppSpacing.xl),
        _ReceiptMeta(
          label: 'Subtotal',
          value: Money(sale.subtotalMinor).format(),
        ),
        if (sale.discountMinor > 0)
          _ReceiptMeta(
            label: 'Discount',
            value: '-${Money(sale.discountMinor).format()}',
          ),
        _ReceiptMeta(
          label: 'Total',
          value: Money(sale.totalMinor).format(),
          prominent: true,
        ),
        _ReceiptMeta(
          label: 'Cash',
          value: Money(sale.amountPaidMinor).format(),
        ),
        _ReceiptMeta(
          label: 'Change',
          value: Money(sale.changeMinor).format(),
        ),
        if (receipt.note != null) ...[
          const SizedBox(height: AppSpacing.md),
          Text('Note: ${receipt.note}', style: textTheme.bodySmall),
        ],
        const SizedBox(height: AppSpacing.lg),
        Center(
          child:
              Text('Thank you for your purchase', style: textTheme.bodySmall),
        ),
      ],
    );
  }
}

class _ReceiptMeta extends StatelessWidget {
  const _ReceiptMeta({
    required this.label,
    required this.value,
    this.prominent = false,
  });

  final String label;
  final String value;
  final bool prominent;

  @override
  Widget build(BuildContext context) {
    final style = prominent ? Theme.of(context).textTheme.titleLarge : null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(value, style: style),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 240,
        child: ZxCard(
          child: Row(
            children: [
              CircleAvatar(child: Icon(icon)),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 4),
                    Text(
                      value,
                      style: Theme.of(context).textTheme.titleLarge,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

String _formatDate(DateTime value) {
  String pad(int number) => number.toString().padLeft(2, '0');
  return '${value.year}-${pad(value.month)}-${pad(value.day)} '
      '${pad(value.hour)}:${pad(value.minute)}';
}
