import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../settings/domain/entities/organization_settings_entities.dart';
import '../../../settings/presentation/providers/organization_settings_providers.dart';
import '../../domain/entities/shift_entities.dart';
import '../providers/shift_providers.dart';

class CashShiftPage extends ConsumerWidget {
  const CashShiftPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final session = ref.watch(sessionControllerProvider);
    final settings = ref.watch(organizationSettingsProvider).value ??
        OrganizationSettings.defaults;
    final openShift = ref.watch(openShiftProvider);
    final history = ref.watch(shiftHistoryProvider);
    final currency = session.business?.currencyCode ?? 'MMK';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: l10n.cashShiftTitle,
          subtitle: l10n.cashShiftSubtitle,
        ),
        const SizedBox(height: AppSpacing.lg),
        Expanded(
          child: ListView(
            children: [
              openShift.when(
                loading: () => const ZxLoading(),
                error: (error, _) => ZxEmptyState(
                  title: 'Could not load the active shift',
                  message: '$error',
                  icon: Icons.error_outline,
                ),
                data: (shift) => shift == null
                    ? _OpenShiftCard(settings: settings)
                    : _ActiveShiftCard(shiftId: shift.id, settings: settings),
              ),
              const SizedBox(height: AppSpacing.xl),
              Text(
                'Shift history',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.md),
              history.when(
                loading: () => const ZxLoading(),
                error: (error, _) => ZxEmptyState(
                  title: 'Could not load shift history',
                  message: '$error',
                ),
                data: (rows) => rows.isEmpty
                    ? const ZxEmptyState(
                        title: 'No shifts yet',
                        message:
                            'Your completed and active shifts will appear here.',
                        icon: Icons.point_of_sale_outlined,
                      )
                    : ZxCard(
                        padding: EdgeInsets.zero,
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: DataTable(
                            columns: const [
                              DataColumn(label: Text('Opened')),
                              DataColumn(label: Text('Closed')),
                              DataColumn(label: Text('Cashier')),
                              DataColumn(label: Text('Float'), numeric: true),
                              DataColumn(
                                label: Text('Expected'),
                                numeric: true,
                              ),
                              DataColumn(label: Text('Counted'), numeric: true),
                              DataColumn(
                                label: Text('Variance'),
                                numeric: true,
                              ),
                              DataColumn(label: Text('Status')),
                              DataColumn(label: Text('Reason / notes')),
                            ],
                            rows: [
                              for (final row in rows)
                                DataRow(
                                  cells: [
                                    DataCell(Text(_dateTime(row.openedAt))),
                                    DataCell(
                                      Text(
                                        row.closedAt == null
                                            ? '—'
                                            : _dateTime(row.closedAt!),
                                      ),
                                    ),
                                    DataCell(Text(row.cashierName)),
                                    DataCell(
                                      Text(
                                        Money(
                                          row.openingFloatMinor,
                                          currencyCode: currency,
                                        ).format(),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        row.expectedCashMinor == null
                                            ? '—'
                                            : Money(
                                                row.expectedCashMinor!,
                                                currencyCode: currency,
                                              ).format(),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        row.countedCashMinor == null
                                            ? '—'
                                            : Money(
                                                row.countedCashMinor!,
                                                currencyCode: currency,
                                              ).format(),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        row.varianceMinor == null
                                            ? '—'
                                            : Money(
                                                row.varianceMinor!,
                                                currencyCode: currency,
                                              ).format(),
                                      ),
                                    ),
                                    DataCell(
                                      Chip(label: Text(row.status.label)),
                                    ),
                                    DataCell(
                                      Text(
                                        row.forceCloseReason ??
                                            row.closeNotes ??
                                            row.notes ??
                                            '—',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ),
              ),
              if (!session.can(ZxPermission.manageShifts.code))
                const Padding(
                  padding: EdgeInsets.only(top: AppSpacing.sm),
                  child:
                      Text('Cashiers can view only their own shift history.'),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _OpenShiftCard extends ConsumerStatefulWidget {
  const _OpenShiftCard({required this.settings});
  final OrganizationSettings settings;

  @override
  ConsumerState<_OpenShiftCard> createState() => _OpenShiftCardState();
}

class _OpenShiftCardState extends ConsumerState<_OpenShiftCard> {
  final _float = TextEditingController(text: '0');
  final _notes = TextEditingController();
  final _approver = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _float.dispose();
    _notes.dispose();
    _approver.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    final amount = int.tryParse(_float.text.trim());
    if (amount == null || amount < 0) {
      _notify('Enter a non-negative opening float in minor units.');
      return;
    }
    setState(() => _busy = true);
    final result = await ref.read(shiftActionsProvider).open(
          openingFloatMinor: amount,
          notes: _notes.text,
          approverUsername: _approver.text,
          approverPassword: _password.text,
        );
    if (!mounted) return;
    setState(() => _busy = false);
    result.fold((failure) => _notify(failure.message), (_) {
      _password.clear();
      _notify('Cash shift opened.');
    });
  }

  void _notify(String message) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(message)));

  @override
  Widget build(BuildContext context) => ZxCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Open a cash shift',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _float,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Opening float (minor units)',
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _notes,
              decoration: const InputDecoration(labelText: 'Opening notes'),
            ),
            if (widget.settings.sharedCashDrawer &&
                widget.settings.requireManagerApprovalSharedDrawer) ...[
              const SizedBox(height: AppSpacing.md),
              const Text('Manager approval required for the shared drawer.'),
              TextField(
                controller: _approver,
                decoration:
                    const InputDecoration(labelText: 'Manager username'),
              ),
              TextField(
                controller: _password,
                obscureText: true,
                decoration:
                    const InputDecoration(labelText: 'Manager password'),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            FilledButton.icon(
              onPressed: _busy ? null : _open,
              icon: const Icon(Icons.lock_open_outlined),
              label: Text(_busy ? 'Opening…' : 'Open shift'),
            ),
          ],
        ),
      );
}

class _ActiveShiftCard extends ConsumerWidget {
  const _ActiveShiftCard({required this.shiftId, required this.settings});
  final String shiftId;
  final OrganizationSettings settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionControllerProvider);
    final shift = ref.watch(openShiftProvider).value;
    final breakdown = ref.watch(shiftBreakdownProvider(shiftId));
    final currency = session.business?.currencyCode ?? 'MMK';
    final manage = session.can(ZxPermission.manageShifts.code);
    if (shift == null) return const SizedBox.shrink();

    return ZxCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Shift open',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    Text('Opened ${_dateTime(shift.openedAt)}'),
                  ],
                ),
              ),
              Chip(
                avatar: const Icon(Icons.circle, size: 12, color: Colors.green),
                label: Text('OPEN · ${_elapsed(shift.openedAt)}'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          breakdown.when(
            loading: () => const LinearProgressIndicator(),
            error: (error, _) => Text('Could not load drawer totals: $error'),
            data: (value) => Wrap(
              spacing: AppSpacing.lg,
              runSpacing: AppSpacing.md,
              children: [
                _Amount(
                  label: 'Opening float',
                  amount: value.openingFloatMinor,
                  currency: currency,
                ),
                _Amount(
                  label: 'Cash sales',
                  amount: value.cashSalesMinor,
                  currency: currency,
                ),
                _Amount(
                  label: 'Cash refunds',
                  amount: -value.cashRefundsMinor,
                  currency: currency,
                ),
                _Amount(
                  label: 'Account payments',
                  amount: value.accountPaymentsMinor,
                  currency: currency,
                ),
                _Amount(
                  label: 'Non-cash sales',
                  amount: value.nonCashSalesMinor,
                  currency: currency,
                ),
                _Amount(
                  label: 'Pay-ins',
                  amount: value.payInsMinor,
                  currency: currency,
                ),
                _Amount(
                  label: 'Pay-outs',
                  amount: -value.payOutsMinor,
                  currency: currency,
                ),
                _Amount(
                  label: 'Expected cash',
                  amount: value.expectedCashMinor,
                  currency: currency,
                  highlight: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            children: [
              OutlinedButton.icon(
                onPressed: () => _drawerDialog(context, ref, shiftId),
                icon: const Icon(Icons.swap_vert),
                label: const Text('Drawer operation'),
              ),
              OutlinedButton.icon(
                onPressed: () => _closeDialog(context, ref, shiftId, settings),
                icon: const Icon(Icons.lock_outline),
                label: const Text('Close shift'),
              ),
              if (manage)
                TextButton.icon(
                  onPressed: () => _forceCloseDialog(context, ref, shiftId),
                  icon: const Icon(Icons.warning_amber_outlined),
                  label: const Text('Force close'),
                  style: TextButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _drawerDialog(
    BuildContext context,
    WidgetRef ref,
    String id,
  ) async {
    final amount = TextEditingController();
    final note = TextEditingController();
    var type = DrawerOperationType.payIn;
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Drawer operation'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<DrawerOperationType>(
                  initialValue: type,
                  items: const [
                    DropdownMenuItem(
                      value: DrawerOperationType.payIn,
                      child: Text('Pay in'),
                    ),
                    DropdownMenuItem(
                      value: DrawerOperationType.payOut,
                      child: Text('Pay out'),
                    ),
                  ],
                  onChanged: (value) => setState(() => type = value ?? type),
                ),
                TextField(
                  controller: amount,
                  keyboardType: TextInputType.number,
                  decoration:
                      const InputDecoration(labelText: 'Amount (minor units)'),
                ),
                TextField(
                  controller: note,
                  decoration: const InputDecoration(
                    labelText: 'Note (required for pay-out)',
                  ),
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
              onPressed: () async {
                final parsed = int.tryParse(amount.text.trim());
                if (parsed == null || parsed <= 0) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(
                      content: Text('Enter an amount greater than zero.'),
                    ),
                  );
                  return;
                }
                final saved =
                    await ref.read(shiftActionsProvider).drawerOperation(
                          shiftId: id,
                          type: type,
                          amountMinor: parsed,
                          note: note.text,
                        );
                if (!dialogContext.mounted) return;
                saved.fold(
                  (failure) => ScaffoldMessenger.of(dialogContext)
                      .showSnackBar(SnackBar(content: Text(failure.message))),
                  (_) => Navigator.pop(dialogContext, true),
                );
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    amount.dispose();
    note.dispose();
    if (result == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Drawer operation recorded.')),
      );
    }
  }

  Future<void> _closeDialog(
    BuildContext context,
    WidgetRef ref,
    String id,
    OrganizationSettings settings,
  ) async {
    final counted = TextEditingController();
    final notes = TextEditingController();
    final expected =
        ref.read(shiftBreakdownProvider(id)).value?.expectedCashMinor;
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Close cash shift'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!settings.blindDrawerClose && expected != null)
                ListTile(
                  title: const Text('Expected cash'),
                  trailing: Text(
                    Money(
                      expected,
                      currencyCode: ref
                              .read(sessionControllerProvider)
                              .business
                              ?.currencyCode ??
                          'MMK',
                    ).format(),
                  ),
                ),
              TextField(
                controller: counted,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Counted cash (minor units)',
                ),
              ),
              TextField(
                controller: notes,
                decoration: const InputDecoration(
                  labelText: 'Close notes / variance explanation',
                ),
              ),
              if (settings.blindDrawerClose)
                const Text(
                  'Expected cash remains hidden during a blind close.',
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
            onPressed: () async {
              final parsed = int.tryParse(counted.text.trim());
              if (parsed == null || parsed < 0) {
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  const SnackBar(
                    content: Text('Enter a non-negative cash count.'),
                  ),
                );
                return;
              }
              final saved = await ref.read(shiftActionsProvider).close(
                    shiftId: id,
                    countedCashMinor: parsed,
                    notes: notes.text,
                  );
              if (!dialogContext.mounted) return;
              saved.fold(
                (failure) => ScaffoldMessenger.of(dialogContext)
                    .showSnackBar(SnackBar(content: Text(failure.message))),
                (_) => Navigator.pop(dialogContext, true),
              );
            },
            child: const Text('Close shift'),
          ),
        ],
      ),
    );
    counted.dispose();
    notes.dispose();
    if (result == true && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Cash shift closed.')));
    }
  }

  Future<void> _forceCloseDialog(
    BuildContext context,
    WidgetRef ref,
    String id,
  ) async {
    final reason = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Force close shift'),
        content: TextField(
          controller: reason,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Required reason'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final saved = await ref
                  .read(shiftActionsProvider)
                  .forceClose(shiftId: id, reason: reason.text);
              if (!dialogContext.mounted) return;
              saved.fold(
                (failure) => ScaffoldMessenger.of(dialogContext)
                    .showSnackBar(SnackBar(content: Text(failure.message))),
                (_) => Navigator.pop(dialogContext, true),
              );
            },
            child: const Text('Force close'),
          ),
        ],
      ),
    );
    reason.dispose();
    if (result == true && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Shift force-closed.')));
    }
  }
}

class _Amount extends StatelessWidget {
  const _Amount({
    required this.label,
    required this.amount,
    required this.currency,
    this.highlight = false,
  });
  final String label;
  final int amount;
  final String currency;
  final bool highlight;

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minWidth: 150),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          border: Border.all(
            color: highlight
                ? Theme.of(context).colorScheme.primary
                : Theme.of(context).dividerColor,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 4),
            Text(
              Money(amount, currencyCode: currency).format(),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ],
        ),
      );
}

String _dateTime(DateTime value) =>
    '${value.year}-${_two(value.month)}-${_two(value.day)} ${_two(value.hour)}:${_two(value.minute)}';
String _elapsed(DateTime openedAt) {
  final elapsed = DateTime.now().difference(openedAt);
  return '${elapsed.inHours}h ${elapsed.inMinutes.remainder(60)}m';
}

String _two(int value) => value.toString().padLeft(2, '0');
