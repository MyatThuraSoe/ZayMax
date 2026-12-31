import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../domain/entities/audit_log_entities.dart';
import '../providers/audit_log_providers.dart';

class AuditLogPage extends ConsumerStatefulWidget {
  const AuditLogPage({super.key});

  @override
  ConsumerState<AuditLogPage> createState() => _AuditLogPageState();
}

class _AuditLogPageState extends ConsumerState<AuditLogPage> {
  final _days = TextEditingController(text: '90');

  @override
  void dispose() {
    _days.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final filter = ref.watch(auditLogFilterProvider);
    final logs = ref.watch(auditLogEntriesProvider);
    final owner = ref.watch(currentMembershipIsOwnerProvider).value ?? false;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: l10n.auditLogsTitle,
          subtitle: l10n.auditLogsSubtitle,
          action: owner
              ? OutlinedButton.icon(
                  onPressed: _purge,
                  icon: const Icon(Icons.delete_sweep_outlined),
                  label: const Text('Purge old logs'),
                )
              : null,
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 200,
              child: TextField(
                decoration: const InputDecoration(labelText: 'User ID filter'),
                onChanged: ref.read(auditLogFilterProvider.notifier).setUser,
              ),
            ),
            SizedBox(
              width: 220,
              child: TextField(
                decoration: const InputDecoration(labelText: 'Action type'),
                onChanged: ref.read(auditLogFilterProvider.notifier).setAction,
              ),
            ),
            SizedBox(
              width: 200,
              child: TextField(
                decoration: const InputDecoration(labelText: 'Entity type'),
                onChanged: ref.read(auditLogFilterProvider.notifier).setEntity,
              ),
            ),
            if (owner)
              SizedBox(
                width: 145,
                child: TextField(
                  controller: _days,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Purge older than (days)',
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
                  ref.read(auditLogFilterProvider.notifier).setDates(
                        range.start,
                        range.end,
                      );
                }
              },
              icon: const Icon(Icons.calendar_month_outlined),
              label:
                  Text(filter.from == null ? 'Date range' : 'Date range set'),
            ),
            TextButton(
              onPressed: ref.read(auditLogFilterProvider.notifier).clear,
              child: const Text('Clear filters'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Expanded(
          child: logs.when(
            loading: () => const ZxLoading(),
            error: (error, _) => ZxEmptyState(
              title: 'Audit logs could not be loaded',
              message: '$error',
              icon: Icons.error_outline,
            ),
            data: (rows) => rows.isEmpty
                ? const ZxEmptyState(
                    title: 'No matching audit logs',
                    message: 'Try adjusting the filters.',
                    icon: Icons.history_outlined,
                  )
                : ZxCard(
                    padding: EdgeInsets.zero,
                    child: SingleChildScrollView(
                      child: DataTable(
                        columns: const [
                          DataColumn(label: Text('Timestamp')),
                          DataColumn(label: Text('User')),
                          DataColumn(label: Text('Action')),
                          DataColumn(label: Text('Entity')),
                          DataColumn(label: Text('Details')),
                        ],
                        rows: [
                          for (final entry in rows.take(auditLogPageSize))
                            DataRow(
                              cells: [
                                DataCell(Text(_formatDate(entry.occurredAt))),
                                DataCell(Text(entry.actorName)),
                                DataCell(Chip(label: Text(entry.action))),
                                DataCell(
                                  Text(
                                    '${entry.entityType} · ${entry.entityId}',
                                  ),
                                ),
                                DataCell(
                                  IconButton(
                                    tooltip: 'Show event details',
                                    onPressed: () =>
                                        _showDetails(context, entry),
                                    icon: const Icon(Icons.subject_outlined),
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Text('Page ${filter.page + 1}'),
            const SizedBox(width: AppSpacing.sm),
            OutlinedButton(
              onPressed: filter.page == 0
                  ? null
                  : () => ref
                      .read(auditLogFilterProvider.notifier)
                      .setPage(filter.page - 1),
              child: const Text('Previous'),
            ),
            const SizedBox(width: AppSpacing.sm),
            OutlinedButton(
              onPressed:
                  logs.value == null || logs.value!.length <= auditLogPageSize
                      ? null
                      : () => ref
                          .read(auditLogFilterProvider.notifier)
                          .setPage(filter.page + 1),
              child: const Text('Next'),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _showDetails(BuildContext context, AuditLogEntry entry) =>
      showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('${entry.action} · ${entry.entityType}'),
          content: SizedBox(
            width: 560,
            child: SingleChildScrollView(
              child: SelectableText(entry.prettyDetails),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        ),
      );

  Future<void> _purge() async {
    final days = int.tryParse(_days.text.trim());
    if (days == null || days < 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a retention period of at least one day.'),
        ),
      );
      return;
    }
    final organizationId = ref.read(sessionControllerProvider).business?.id;
    if (organizationId == null) return;
    final count = await ref.read(auditLogRepositoryProvider).countOlderThan(
          organizationId: organizationId,
          days: days,
        );
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Purge audit logs?'),
        content: Text(
          'Delete $count log entries older than $days days? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Purge'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final result = await ref.read(auditLogActionsProvider).purge(days);
    if (!mounted) return;
    result.fold(
      (failure) => ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(failure.message))),
      (deleted) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$deleted audit log entries purged.')),
      ),
    );
  }
}

String _formatDate(DateTime value) =>
    '${value.year}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')} ${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
