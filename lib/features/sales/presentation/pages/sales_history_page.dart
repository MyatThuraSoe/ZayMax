import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../printing/domain/entities/printing_entities.dart';
import '../../../printing/presentation/providers/printing_actions.dart';
import '../../../printing/presentation/providers/printing_providers.dart';
import '../../domain/entities/sales_entities.dart';
import '../providers/sales_providers.dart';

class SalesHistoryPage extends ConsumerWidget {
  const SalesHistoryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionControllerProvider);
    final sales = ref.watch(salesHistoryProvider);
    final filter = ref.watch(salesHistoryFilterProvider);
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
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 320,
              child: TextField(
                onChanged:
                    ref.read(salesHistoryFilterProvider.notifier).setQuery,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Search receipt, customer or cashier',
                  isDense: true,
                ),
              ),
            ),
            OutlinedButton.icon(
              onPressed: () async {
                final range = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(2000),
                  lastDate: DateTime.now(),
                  initialDateRange: filter.from == null ||
                          filter.through == null
                      ? null
                      : DateTimeRange(
                          start: filter.from!,
                          end:
                              filter.through!.subtract(const Duration(days: 1)),
                        ),
                );
                if (range != null) {
                  ref.read(salesHistoryFilterProvider.notifier).setDates(
                        range.start,
                        range.end,
                      );
                }
              },
              icon: const Icon(Icons.calendar_month_outlined),
              label: Text(
                filter.from == null
                    ? 'Date range'
                    : '${_formatDate(filter.from!)} – '
                        '${_formatDate(filter.through!.subtract(const Duration(days: 1)))}',
              ),
            ),
            if (filter.query.isNotEmpty || filter.from != null)
              TextButton(
                onPressed: ref.read(salesHistoryFilterProvider.notifier).clear,
                child: const Text('Clear filters'),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Expanded(
          child: sales.when(
            loading: () => const ZxLoading(),
            error: (error, _) => ZxEmptyState(
              title: 'Could not load sales',
              message: '$error',
              icon: Icons.error_outline,
            ),
            data: (rows) => Column(
              children: [
                Expanded(
                  child: rows.isEmpty
                      ? ZxEmptyState(
                          title: filter.query.isEmpty && filter.from == null
                              ? 'No sales yet'
                              : 'No matching sales',
                          message: filter.query.isEmpty && filter.from == null
                              ? 'Completed sales appear here with receipt numbers.'
                              : 'Try changing or clearing the selected filters.',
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
                                  DataColumn(
                                      label: Text('Items'), numeric: true),
                                  DataColumn(
                                      label: Text('Total'), numeric: true),
                                ],
                                rows: [
                                  for (final sale
                                      in rows.take(salesHistoryPageSize))
                                    DataRow(
                                      onSelectChanged: (_) =>
                                          context.go('/sales/${sale.id}'),
                                      cells: [
                                        DataCell(Text(sale.receiptNumber)),
                                        DataCell(Text(
                                            _formatDate(sale.completedAt))),
                                        DataCell(Text(
                                            sale.customerName ?? 'Walk-in')),
                                        DataCell(Text(sale.cashierName)),
                                        DataCell(Text('${sale.itemQuantity}')),
                                        DataCell(Text(
                                            Money(sale.totalMinor).format())),
                                      ],
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text('Page ${filter.page + 1}'),
                      const SizedBox(width: AppSpacing.sm),
                      OutlinedButton(
                        onPressed: filter.page == 0
                            ? null
                            : () => ref
                                .read(salesHistoryFilterProvider.notifier)
                                .setPage(filter.page - 1),
                        child: const Text('Previous'),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      OutlinedButton(
                        onPressed: rows.length <= salesHistoryPageSize
                            ? null
                            : () => ref
                                .read(salesHistoryFilterProvider.notifier)
                                .setPage(filter.page + 1),
                        child: const Text('Next'),
                      ),
                    ],
                  ),
                ),
              ],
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
      final configuration = await ref.read(printerConfigurationProvider.future);
      if (!context.mounted) return;
      final printingActions = ref.read(printingActionsProvider);
      if (!printingActions.requiresMyanmarRaster(receipt, configuration)) {
        final printed = await printingActions.printReceipt(receipt);
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              printed ? 'Receipt sent to printer.' : 'Printing cancelled.',
            ),
          ),
        );
        return;
      }
      final imageKey = GlobalKey();
      var busy = false;
      String? errorMessage;
      final printed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: const Text('Print receipt'),
            content: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 520,
                maxHeight: MediaQuery.sizeOf(context).height * 0.7,
              ),
              child: SingleChildScrollView(
                child: RepaintBoundary(
                  key: imageKey,
                  child: SizedBox(
                    width: configuration.receiptWidthMm * 96 / 25.4,
                    child: Theme(
                      data: ThemeData.light(),
                      child: Material(
                        color: Colors.white,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: _ReceiptBody(
                            receipt: receipt,
                            configuration: configuration,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            actions: [
              if (errorMessage != null)
                SizedBox(
                  width: 320,
                  child: Text(
                    errorMessage!,
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                ),
              TextButton(
                onPressed: busy ? null : () => Navigator.pop(dialogContext),
                child: const Text('Cancel'),
              ),
              FilledButton.icon(
                onPressed: busy
                    ? null
                    : () async {
                        setDialogState(() {
                          busy = true;
                          errorMessage = null;
                        });
                        ui.Image? image;
                        try {
                          final renderObject =
                              imageKey.currentContext?.findRenderObject();
                          if (renderObject is! RenderRepaintBoundary ||
                              !renderObject.hasSize) {
                            throw StateError(
                              'The receipt preview is not ready to print.',
                            );
                          }
                          image = await renderObject.toImage(pixelRatio: 3);
                          final imageBytes = await image.toByteData(
                            format: ui.ImageByteFormat.png,
                          );
                          if (imageBytes == null) {
                            throw StateError(
                              'Could not encode the receipt preview.',
                            );
                          }
                          final result = await ref
                              .read(printingActionsProvider)
                              .printReceipt(
                                receipt,
                                rasterImage: imageBytes.buffer.asUint8List(),
                                imageAspectRatio: renderObject.size.height /
                                    renderObject.size.width,
                              );
                          if (dialogContext.mounted) {
                            Navigator.pop(dialogContext, result);
                          }
                        } catch (error) {
                          if (dialogContext.mounted) {
                            setDialogState(() {
                              busy = false;
                              errorMessage = 'Could not print receipt: $error';
                            });
                          }
                        } finally {
                          image?.dispose();
                        }
                      },
                icon: busy
                    ? const SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.print_outlined),
                label: Text(busy ? 'Printing...' : 'Print'),
              ),
            ],
          ),
        ),
      );
      if (!context.mounted || printed == null) return;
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
  const _ReceiptBody({required this.receipt, this.configuration});
  final SaleReceipt receipt;
  final PrinterConfiguration? configuration;

  @override
  Widget build(BuildContext context) {
    final sale = receipt.sale;
    final textTheme = Theme.of(context).textTheme;
    final config = configuration;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (config?.showShopName ?? true)
          Center(
            child:
                Text(receipt.organizationName, style: textTheme.headlineSmall),
          ),
        if (config?.receiptHeader?.trim().isNotEmpty == true)
          Center(child: Text(config!.receiptHeader!.trim())),
        if ((config?.showAddress ?? true) &&
            config?.receiptAddress?.trim().isNotEmpty == true)
          Center(child: Text(config!.receiptAddress!.trim())),
        if ((config?.showPhone ?? true) &&
            config?.receiptPhone?.trim().isNotEmpty == true)
          Center(child: Text(config!.receiptPhone!.trim())),
        Center(child: Text(receipt.branchName, style: textTheme.bodySmall)),
        if (config?.receiptMainMessage?.trim().isNotEmpty == true)
          Center(child: Text(config!.receiptMainMessage!.trim())),
        const SizedBox(height: AppSpacing.md),
        _ReceiptMeta(label: 'Receipt', value: sale.receiptNumber),
        _ReceiptMeta(label: 'Date', value: _formatDate(sale.completedAt)),
        if (config?.showCashier ?? true)
          _ReceiptMeta(label: 'Cashier', value: receipt.cashierName),
        if (config?.showCustomer ?? true)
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
        if ((config?.showDiscount ?? true) && sale.discountMinor > 0)
          _ReceiptMeta(
            label: 'Discount',
            value: '-${Money(sale.discountMinor).format()}',
          ),
        if (sale.taxMinor > 0)
          _ReceiptMeta(label: 'Tax', value: Money(sale.taxMinor).format()),
        _ReceiptMeta(
          label: 'Total',
          value: Money(sale.totalMinor).format(),
          prominent: true,
        ),
        _ReceiptMeta(
          label: 'Paid',
          value: Money(sale.amountPaidMinor).format(),
        ),
        if (sale.totalMinor > sale.amountPaidMinor)
          _ReceiptMeta(
            label: 'On account',
            value: Money(sale.totalMinor - sale.amountPaidMinor).format(),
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
          child: Text(
            config?.receiptFooter?.trim().isNotEmpty == true
                ? config!.receiptFooter!.trim()
                : 'Thank you for your purchase',
            style: textTheme.bodySmall,
          ),
        ),
        if (config?.showQr ?? false) const SizedBox(height: 72),
        if (config?.showQr ?? false) const SizedBox(height: 72),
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
