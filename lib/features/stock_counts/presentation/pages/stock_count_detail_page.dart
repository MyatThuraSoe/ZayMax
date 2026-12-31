import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../domain/entities/stock_count_entities.dart';
import '../providers/stock_count_providers.dart';

class StockCountDetailPage extends ConsumerStatefulWidget {
  const StockCountDetailPage({required this.sheetId, super.key});
  final String sheetId;

  @override
  ConsumerState<StockCountDetailPage> createState() =>
      _StockCountDetailPageState();
}

class _StockCountDetailPageState extends ConsumerState<StockCountDetailPage> {
  final Map<String, TextEditingController> _controllers = {};
  bool _busy = false;

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  TextEditingController _controllerFor(StockCountLineDetail line) {
    return _controllers.putIfAbsent(
      line.variantId,
      () => TextEditingController(
        text: line.countedQty?.toString() ?? '',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(stockCountDetailProvider(widget.sheetId));
    final canManage = ref
        .watch(sessionControllerProvider)
        .can(ZxPermission.manageStockCounts.code);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Back to stock counts',
              onPressed: () => context.go('/stock-counts'),
              icon: const Icon(Icons.arrow_back),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: detail.when(
                loading: () => const Text('Stock count'),
                error: (error, _) => const Text('Stock count'),
                data: (value) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      value?.summary.scopeDescription ?? 'Stock count',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    if (value != null)
                      Text(
                        '${value.summary.branchName} • '
                        '${value.summary.status.label}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        Expanded(
          child: detail.when(
            loading: () => const ZxLoading(),
            error: (error, _) => ZxEmptyState(
              title: 'Could not load stock count',
              message: '$error',
              icon: Icons.error_outline,
            ),
            data: (value) {
              if (value == null) {
                return const ZxEmptyState(
                  title: 'Stock count not found',
                  message: 'This sheet may have been removed.',
                  icon: Icons.fact_check_outlined,
                );
              }
              final summary = value.summary;
              final editable = summary.status.isEditable && canManage;
              return SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ZxCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Wrap(
                            spacing: AppSpacing.md,
                            runSpacing: AppSpacing.md,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              _Metric(
                                label: 'Lines counted',
                                value:
                                    '${summary.countedLineCount}/${summary.lineCount}',
                              ),
                              _Metric(
                                label: 'Differing lines',
                                value: '${summary.differingLineCount}',
                              ),
                              _Metric(
                                label: 'Total variance value',
                                value: Money(
                                  summary.totalVarianceValueMinor,
                                ).format(),
                              ),
                              _Metric(
                                label: 'Status',
                                value: summary.status.label,
                              ),
                            ],
                          ),
                          if (summary.rejectReason != null) ...[
                            const SizedBox(height: AppSpacing.md),
                            Text(
                              'Rejected: ${summary.rejectReason}',
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          ],
                          const SizedBox(height: AppSpacing.md),
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.sm,
                            children: [
                              if (editable) ...[
                                OutlinedButton.icon(
                                  onPressed: _busy ? null : () => _refreshAbc(),
                                  icon: const Icon(Icons.refresh),
                                  label: const Text('Refresh ABC'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: _busy ? null : () => _save(false),
                                  icon: const Icon(Icons.save_outlined),
                                  label: const Text('Save counts'),
                                ),
                                FilledButton.icon(
                                  onPressed: _busy ? null : _submit,
                                  icon: const Icon(Icons.send_outlined),
                                  label: const Text('Submit'),
                                ),
                              ],
                              if (summary.status.isSubmitted && canManage) ...[
                                FilledButton.icon(
                                  onPressed: _busy ? null : _approve,
                                  icon: const Icon(Icons.check_circle_outline),
                                  label: const Text('Approve'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: _busy ? null : _reject,
                                  icon: const Icon(Icons.cancel_outlined),
                                  label: const Text('Reject'),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    ZxCard(
                      padding: EdgeInsets.zero,
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: DataTable(
                          columns: const [
                            DataColumn(label: Text('Product / variant')),
                            DataColumn(label: Text('ABC')),
                            DataColumn(
                              label: Text('System snapshot'),
                              numeric: true,
                            ),
                            DataColumn(label: Text('Counted'), numeric: true),
                            DataColumn(
                              label: Text('Variance'),
                              numeric: true,
                            ),
                            DataColumn(
                              label: Text('Variance value'),
                              numeric: true,
                            ),
                          ],
                          rows: [
                            for (final line in value.lines)
                              _buildRow(line, editable),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  DataRow _buildRow(StockCountLineDetail line, bool editable) {
    final controller = _controllerFor(line);
    final parsed = int.tryParse(controller.text.trim());
    final variance = parsed == null ? null : parsed - line.systemQtySnapshot;
    final varianceColor = variance == null || variance == 0
        ? null
        : variance > 0
            ? Colors.green.shade700
            : Theme.of(context).colorScheme.error;
    return DataRow(
      cells: [
        DataCell(
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                line.displayName,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              Text(
                line.sku,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        DataCell(
          Chip(
            label: Text(line.abcClass.code),
            visualDensity: VisualDensity.compact,
          ),
        ),
        DataCell(Text('${line.systemQtySnapshot}')),
        DataCell(
          editable
              ? SizedBox(
                  width: 80,
                  child: TextField(
                    controller: controller,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.end,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      isDense: true,
                      hintText: '0',
                    ),
                  ),
                )
              : Text(line.countedQty?.toString() ?? '-'),
        ),
        DataCell(
          Text(
            variance == null
                ? '-'
                : variance > 0
                    ? '+$variance'
                    : '$variance',
            style: TextStyle(
              color: varianceColor,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        DataCell(
          Text(
            variance == null
                ? '-'
                : Money(variance.abs() * line.unitCostMinorSnapshot).format(),
          ),
        ),
      ],
    );
  }

  Future<bool> _save(bool showMessage) async {
    final value = ref.read(stockCountDetailProvider(widget.sheetId)).value;
    if (value == null) return false;
    final counts = <StockCountCountInput>[];
    for (final line in value.lines) {
      final text = _controllerFor(line).text.trim();
      int? parsed;
      if (text.isNotEmpty) {
        parsed = int.tryParse(text);
        if (parsed == null || parsed < 0) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Enter a whole number of zero or more.'),
            ),
          );
          return false;
        }
      }
      counts.add(
        StockCountCountInput(variantId: line.variantId, countedQty: parsed),
      );
    }
    setState(() => _busy = true);
    final result = await ref
        .read(stockCountActionsProvider)
        .saveCounts(widget.sheetId, counts);
    if (!mounted) return false;
    setState(() => _busy = false);
    return result.fold(
      (failure) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(failure.message)),
        );
        return false;
      },
      (_) {
        if (showMessage) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Counts saved.')),
          );
        }
        return true;
      },
    );
  }

  Future<void> _submit() async {
    final saved = await _save(false);
    if (!saved || !mounted) return;
    setState(() => _busy = true);
    final result =
        await ref.read(stockCountActionsProvider).submitSheet(widget.sheetId);
    if (!mounted) return;
    setState(() => _busy = false);
    result.fold(
      (failure) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failure.message)),
      ),
      (approval) {
        if (approval == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Stock count submitted for approval.'),
            ),
          );
        } else {
          _showApprovalDialog(approval, auto: true);
        }
      },
    );
  }

  Future<void> _approve() async {
    setState(() => _busy = true);
    final result =
        await ref.read(stockCountActionsProvider).approveSheet(widget.sheetId);
    if (!mounted) return;
    setState(() => _busy = false);
    result.fold(
      (failure) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failure.message)),
      ),
      (approval) => _showApprovalDialog(approval, auto: false),
    );
  }

  Future<void> _reject() async {
    final reason = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reject stock count'),
        content: TextField(
          controller: reason,
          autofocus: true,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Rejection reason (required)',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (reason.text.trim().isEmpty) return;
              Navigator.pop(dialogContext, true);
            },
            child: const Text('Reject'),
          ),
        ],
      ),
    );
    final text = reason.text.trim();
    reason.dispose();
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    final result = await ref
        .read(stockCountActionsProvider)
        .rejectSheet(widget.sheetId, text);
    if (!mounted) return;
    setState(() => _busy = false);
    result.fold(
      (failure) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failure.message)),
      ),
      (_) => ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Stock count rejected.')),
      ),
    );
  }

  Future<void> _refreshAbc() async {
    setState(() => _busy = true);
    final result =
        await ref.read(stockCountActionsProvider).refreshAbc(widget.sheetId);
    if (!mounted) return;
    setState(() => _busy = false);
    result.fold(
      (failure) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failure.message)),
      ),
      (_) => ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ABC classes refreshed.')),
      ),
    );
  }

  Future<void> _showApprovalDialog(
    StockCountApprovalResult approval, {
    required bool auto,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(auto ? 'Auto-approved' : 'Stock count approved'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${approval.adjustedLineCount} line(s) adjusted through the '
              'stock ledger.',
            ),
            const SizedBox(height: 8),
            Text(
              'Total variance value: '
              '${Money(approval.totalVarianceValueMinor).format()}',
            ),
            if (approval.hasDrift) ...[
              const SizedBox(height: 12),
              Text(
                'Stock changed after this count was snapshotted for '
                '${approval.driftedVariantLabels.length} line(s); the ledger '
                'was balanced against current stock:',
                style: TextStyle(
                  color: Theme.of(dialogContext).colorScheme.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(approval.driftedVariantLabels.join(', ')),
            ],
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 190,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 4),
            Text(
              value,
              style: Theme.of(context).textTheme.titleMedium,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      );
}
