import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../providers/accounting_providers.dart';

class AccountingPage extends ConsumerWidget {
  const AccountingPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final period = ref.watch(accountingPeriodProvider);
    final summary = ref.watch(accountingSummaryProvider);
    final journal = ref.watch(accountingJournalProvider);
    final monthClosed = ref.watch(accountingMonthClosedProvider);
    final session = ref.watch(sessionControllerProvider);

    return ListView(
      children: [
        PageHeader(
          title: 'Accounting ledger',
          subtitle:
              'Double-entry monthly ledger derived from real transactions.',
          action: OutlinedButton.icon(
            onPressed: () => _pickMonth(context, ref, period),
            icon: const Icon(Icons.calendar_month_outlined),
            label: Text(_month(period.start)),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        ZxCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Monthly account totals',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.md),
              summary.when(
                loading: () => const ZxLoading(),
                error: (error, _) => Text('Could not load summary: $error'),
                data: (value) => value == null
                    ? const Text('Select a business.')
                    : Column(
                        children: [
                          for (final account in value.accounts)
                            ListTile(
                              dense: true,
                              title: Text(
                                '${account.code} · ${account.name}',
                              ),
                              subtitle: Text(account.accountType),
                              trailing: Text(
                                'Dr ${Money(account.debitMinor).format()}  '
                                'Cr ${Money(account.creditMinor).format()}',
                              ),
                            ),
                          const Divider(),
                          Text(
                            'Debits ${Money(value.debitMinor).format()} · '
                            'Credits ${Money(value.creditMinor).format()}',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ],
                      ),
              ),
              const SizedBox(height: AppSpacing.md),
              monthClosed.when(
                loading: () => FilledButton.icon(
                  onPressed: null,
                  icon: const Icon(Icons.lock_outline),
                  label: const Text('Checking month status…'),
                ),
                error: (error, _) =>
                    Text('Could not check month status: $error'),
                data: (isClosed) => isClosed
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text('This month is closed.'),
                          const SizedBox(height: AppSpacing.sm),
                          OutlinedButton.icon(
                            onPressed: session.business == null ||
                                    session.user == null ||
                                    !session.can(
                                      ZxPermission.manageAccounting.code,
                                    )
                                ? null
                                : () => _reopenMonth(context, ref, period),
                            icon: const Icon(Icons.lock_open_outlined),
                            label: const Text('Reopen this month'),
                          ),
                        ],
                      )
                    : FilledButton.icon(
                        onPressed: session.business == null ||
                                session.user == null ||
                                !session.can(
                                  ZxPermission.manageAccounting.code,
                                )
                            ? null
                            : () => _closeMonth(context, ref, period),
                        icon: const Icon(Icons.lock_outline),
                        label: const Text('Close this month'),
                      ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        ZxCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Journal',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.md),
              journal.when(
                loading: () => const ZxLoading(),
                error: (error, _) => Text('Could not load journal: $error'),
                data: (rows) => rows.isEmpty
                    ? const Text('No accounting entries for this month.')
                    : Column(
                        children: [
                          for (final row in rows)
                            ListTile(
                              dense: true,
                              title: Text(
                                '${row.accountCode} · ${row.accountName}',
                              ),
                              subtitle: Text(row.transactionType),
                              trailing: Text(
                                row.debitMinor > 0
                                    ? 'Dr ${Money(row.debitMinor).format()}'
                                    : 'Cr ${Money(row.creditMinor).format()}',
                              ),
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

  Future<void> _pickMonth(
    BuildContext context,
    WidgetRef ref,
    DateTimeRange period,
  ) async {
    final picked = await showDatePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDate: period.start,
    );
    if (picked == null) return;
    ref.read(accountingPeriodProvider.notifier).set(
          DateTime(picked.year, picked.month, 1),
          DateTime(picked.year, picked.month + 1, 1),
        );
  }

  Future<void> _closeMonth(
    BuildContext context,
    WidgetRef ref,
    DateTimeRange period,
  ) async {
    final confirmation = _month(period.start);
    final controller = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Close accounting month?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                  'Type $confirmation to confirm. The current month cannot be closed.'),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: controller,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(labelText: 'Month'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: controller.text.trim() == confirmation
                  ? () => Navigator.pop(dialogContext, true)
                  : null,
              child: const Text('Close month'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (confirmed != true || !context.mounted) return;

    final session = ref.read(sessionControllerProvider);
    final organizationId = session.business?.id;
    final userId = session.user?.id;
    if (organizationId == null || userId == null) return;
    final result = await ref.read(accountingRepositoryProvider).closeMonth(
          organizationId: organizationId,
          userId: userId,
          from: period.start,
          to: period.end,
        );
    if (!context.mounted) return;
    result.fold(
      (failure) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failure.message)),
      ),
      (_) {
        ref.invalidate(accountingSummaryProvider);
        ref.invalidate(accountingJournalProvider);
        ref.invalidate(accountingMonthClosedProvider);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Month closed successfully.')),
        );
      },
    );
  }

  Future<void> _reopenMonth(
    BuildContext context,
    WidgetRef ref,
    DateTimeRange period,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reopen accounting month?'),
        content: Text(
          'Reopen ${_month(period.start)} to allow transactions to be recorded in this period?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Reopen month'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final session = ref.read(sessionControllerProvider);
    final organizationId = session.business?.id;
    final userId = session.user?.id;
    if (organizationId == null || userId == null) return;
    final result = await ref.read(accountingRepositoryProvider).reopenMonth(
          organizationId: organizationId,
          userId: userId,
          from: period.start,
          to: period.end,
        );
    if (!context.mounted) return;
    result.fold(
      (failure) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failure.message)),
      ),
      (_) {
        ref.invalidate(accountingMonthClosedProvider);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Month reopened successfully.')),
        );
      },
    );
  }

  static String _month(DateTime value) =>
      '${value.year}-${value.month.toString().padLeft(2, '0')}';
}
