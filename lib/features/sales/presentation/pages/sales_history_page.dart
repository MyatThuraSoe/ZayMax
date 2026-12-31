import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../l10n/app_localizations.dart';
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
    final l10n = AppLocalizations.of(context)!;
    final session = ref.watch(sessionControllerProvider);
    final sales = ref.watch(salesHistoryProvider);
    final filter = ref.watch(salesHistoryFilterProvider);
    final today =
        ref.watch(dailySalesSummaryProvider).value ?? DailySalesSummary.empty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: l10n.navSales,
          subtitle: l10n.salesPageSubtitle(
            session.branch?.name ?? l10n.thisBranch,
          ),
          action: session.can(ZxPermission.processSales.code)
              ? FilledButton.icon(
                  onPressed: () => context.go('/pos'),
                  icon: const Icon(Icons.point_of_sale_outlined),
                  label: Text(l10n.openPos),
                )
              : null,
        ),
        const SizedBox(height: AppSpacing.lg),
        Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.md,
          children: [
            _Metric(
              label: l10n.salesTodayTransactions,
              value: '${today.transactionCount}',
              icon: Icons.receipt_long_outlined,
            ),
            _Metric(
              label: l10n.salesTodayRevenue,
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
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: l10n.salesSearchHint,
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
                    ? l10n.dateRange
                    : '${_formatDate(filter.from!)} – '
                        '${_formatDate(filter.through!.subtract(const Duration(days: 1)))}',
              ),
            ),
            if (filter.query.isNotEmpty || filter.from != null)
              TextButton(
                onPressed: ref.read(salesHistoryFilterProvider.notifier).clear,
                child: Text(l10n.clearFilters),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Expanded(
          child: sales.when(
            loading: () => const ZxLoading(),
            error: (error, _) => ZxEmptyState(
              title: l10n.salesLoadError,
              message: '$error',
              icon: Icons.error_outline,
            ),
            data: (rows) => Column(
              children: [
                Expanded(
                  child: rows.isEmpty
                      ? ZxEmptyState(
                          title: filter.query.isEmpty && filter.from == null
                              ? l10n.noSalesYet
                              : l10n.noMatchingSales,
                          message: filter.query.isEmpty && filter.from == null
                              ? l10n.salesEmptyHint
                              : l10n.filtersEmptyHint,
                          icon: Icons.receipt_long_outlined,
                          action: session.can(ZxPermission.processSales.code)
                              ? FilledButton(
                                  onPressed: () => context.go('/pos'),
                                  child: Text(l10n.startSelling),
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
                                columns: [
                                  DataColumn(label: Text(l10n.receipt)),
                                  DataColumn(label: Text(l10n.completed)),
                                  DataColumn(label: Text(l10n.customer)),
                                  DataColumn(label: Text(l10n.cashier)),
                                  DataColumn(
                                    label: Text(l10n.items),
                                    numeric: true,
                                  ),
                                  DataColumn(
                                    label: Text(l10n.total),
                                    numeric: true,
                                  ),
                                  const DataColumn(label: Text('Status')),
                                ],
                                rows: [
                                  for (final sale
                                      in rows.take(salesHistoryPageSize))
                                    DataRow(
                                      onSelectChanged: (_) =>
                                          context.go('/sales/${sale.id}'),
                                      cells: [
                                        DataCell(Text(sale.receiptNumber)),
                                        DataCell(
                                          Text(
                                            _formatDate(sale.completedAt),
                                          ),
                                        ),
                                        DataCell(
                                          Text(
                                            sale.customerName ?? 'Walk-in',
                                          ),
                                        ),
                                        DataCell(Text(sale.cashierName)),
                                        DataCell(Text('${sale.itemQuantity}')),
                                        DataCell(
                                          Text(
                                            Money(sale.totalMinor).format(),
                                          ),
                                        ),
                                        DataCell(
                                          Chip(label: Text(sale.status)),
                                        ),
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
                      Text(l10n.pageNumber('${filter.page + 1}')),
                      const SizedBox(width: AppSpacing.sm),
                      OutlinedButton(
                        onPressed: filter.page == 0
                            ? null
                            : () => ref
                                .read(salesHistoryFilterProvider.notifier)
                                .setPage(filter.page - 1),
                        child: Text(l10n.previousPage),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      OutlinedButton(
                        onPressed: rows.length <= salesHistoryPageSize
                            ? null
                            : () => ref
                                .read(salesHistoryFilterProvider.notifier)
                                .setPage(filter.page + 1),
                        child: Text(l10n.nextPage),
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
    final l10n = AppLocalizations.of(context)!;
    final session = ref.watch(sessionControllerProvider);
    final receipt = ref.watch(saleReceiptProvider(saleId));
    final canRefund = session.can(ZxPermission.refundTransactions.code);
    final canVoid = session.can(ZxPermission.voidSales.code);
    final receiptData = receipt.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: l10n.receiptTitle,
          subtitle: l10n.storedSaleRecord,
          action: Wrap(
            spacing: AppSpacing.sm,
            children: [
              OutlinedButton.icon(
                onPressed: () => context.go('/sales'),
                icon: const Icon(Icons.arrow_back),
                label: Text(l10n.allSales),
              ),
              if (receiptData != null)
                OutlinedButton.icon(
                  onPressed: () => _printReceipt(context, ref, receiptData),
                  icon: const Icon(Icons.print_outlined),
                  label: Text(l10n.printReceipt),
                ),
              if (canRefund && receiptData?.status != 'voided')
                FilledButton.icon(
                  onPressed: () => context.go('/sales/$saleId/return'),
                  icon: const Icon(Icons.assignment_return_outlined),
                  label: Text(l10n.returnItems),
                ),
              if (canVoid && receiptData?.status == 'completed')
                FilledButton.icon(
                  onPressed: () => _confirmVoidSale(context, ref, saleId),
                  icon: const Icon(Icons.block_outlined),
                  label: Text(l10n.voidSaleAction),
                  style: FilledButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.error,
                    foregroundColor: Theme.of(context).colorScheme.onError,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Expanded(
          child: receipt.when(
            loading: () => const ZxLoading(),
            error: (error, _) => ZxEmptyState(
              title: l10n.receiptLoadError,
              message: '$error',
              icon: Icons.error_outline,
            ),
            data: (data) => data == null
                ? ZxEmptyState(
                    title: l10n.saleNotFound,
                    message: l10n.receiptNotInBusiness,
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
    final l10n = AppLocalizations.of(context)!;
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
              printed ? l10n.receiptSentToPrinter : l10n.printingCancelled,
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
            title: Text(l10n.printReceipt),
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
                child: Text(l10n.cancel),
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
                              l10n.receiptPreviewNotReady,
                            );
                          }
                          image = await renderObject.toImage(pixelRatio: 3);
                          final imageBytes = await image.toByteData(
                            format: ui.ImageByteFormat.png,
                          );
                          if (imageBytes == null) {
                            throw StateError(
                              l10n.couldNotEncodeReceiptPreview,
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
                              errorMessage =
                                  l10n.couldNotPrintReceipt('$error');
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
                label: Text(busy ? l10n.printing : l10n.print),
              ),
            ],
          ),
        ),
      );
      if (!context.mounted || printed == null) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            printed ? l10n.receiptSentToPrinter : l10n.printingCancelled,
          ),
        ),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.couldNotPrintReceipt('$error'))),
      );
    }
  }
}

Future<void> _confirmVoidSale(
  BuildContext context,
  WidgetRef ref,
  String saleId,
) async {
  final l10n = AppLocalizations.of(context)!;
  final reason = TextEditingController();
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text(l10n.voidSaleAction),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'This action reverses the sale and restocks its items. It cannot be undone.',
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: reason,
                autofocus: true,
                maxLines: 3,
                onChanged: (_) => setState(() {}),
                decoration:
                    InputDecoration(labelText: l10n.voidSaleReasonRequired),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: reason.text.trim().isEmpty
                ? null
                : () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            child: Text(l10n.voidSaleAction),
          ),
        ],
      ),
    ),
  );
  final note = reason.text;
  reason.dispose();
  if (confirmed != true || !context.mounted) return;
  final result = await ref.read(salesActionsProvider).voidSale(
        saleId: saleId,
        reason: note,
      );
  if (!context.mounted) return;
  result.fold(
    (failure) => ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(failure.message)),
    ),
    (_) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.saleVoidedNotice)),
      );
      context.go('/sales/$saleId');
    },
  );
}

class _ReceiptBody extends StatelessWidget {
  const _ReceiptBody({required this.receipt, this.configuration});
  final SaleReceipt receipt;
  final PrinterConfiguration? configuration;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final sale = receipt.sale;
    final textTheme = Theme.of(context).textTheme;
    final config = configuration;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (receipt.isVoided)
          Container(
            margin: const EdgeInsets.only(bottom: AppSpacing.md),
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.errorContainer,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              children: [
                Text(
                  l10n.voidedSaleBanner,
                  style: textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                if (receipt.voidReason != null) Text(receipt.voidReason!),
              ],
            ),
          ),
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
        _ReceiptMeta(label: l10n.receipt, value: sale.receiptNumber),
        _ReceiptMeta(label: l10n.date, value: _formatDate(sale.completedAt)),
        if (config?.showCashier ?? true)
          _ReceiptMeta(label: l10n.cashier, value: receipt.cashierName),
        if (config?.showCustomer ?? true)
          _ReceiptMeta(
            label: l10n.customer,
            value: receipt.customerName ?? l10n.walkIn,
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
          label: l10n.subtotal,
          value: Money(sale.subtotalMinor).format(),
        ),
        if ((config?.showDiscount ?? true) && sale.discountMinor > 0)
          _ReceiptMeta(
            label: l10n.discount,
            value: '-${Money(sale.discountMinor).format()}',
          ),
        if (sale.taxMinor > 0)
          _ReceiptMeta(label: l10n.tax, value: Money(sale.taxMinor).format()),
        _ReceiptMeta(
          label: l10n.total,
          value: Money(sale.totalMinor).format(),
          prominent: true,
        ),
        _ReceiptMeta(
          label: l10n.paid,
          value: Money(sale.amountPaidMinor).format(),
        ),
        if (sale.totalMinor > sale.amountPaidMinor)
          _ReceiptMeta(
            label: l10n.onAccount,
            value: Money(sale.totalMinor - sale.amountPaidMinor).format(),
          ),
        _ReceiptMeta(
          label: l10n.change,
          value: Money(sale.changeMinor).format(),
        ),
        if (receipt.note != null) ...[
          const SizedBox(height: AppSpacing.md),
          Text(l10n.notePrefix(receipt.note!), style: textTheme.bodySmall),
        ],
        const SizedBox(height: AppSpacing.lg),
        Center(
          child: Text(
            config?.receiptFooter?.trim().isNotEmpty == true
                ? config!.receiptFooter!.trim()
                : l10n.thankYouForPurchase,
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
