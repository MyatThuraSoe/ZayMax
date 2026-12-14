import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:printing/printing.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/sync/providers/sync_providers.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../printing/domain/entities/printing_entities.dart';
import '../../../printing/presentation/providers/printing_providers.dart';
import '../providers/maintenance_providers.dart';

class MaintenancePage extends ConsumerWidget {
  const MaintenancePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionControllerProvider);
    final deviceId = ref.watch(deviceIdProvider);
    final pending = ref.watch(
      pendingSyncCountProvider(session.business?.id),
    );

    return ListView(
      children: [
        const PageHeader(
          title: 'Maintenance',
          subtitle:
              'Printer setup, database backup and cloud readiness.',
        ),
        const SizedBox(height: AppSpacing.lg),
        const _PrinterConfigurationCard(),
        const SizedBox(height: AppSpacing.lg),
        ZxCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Database backup and restore',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.sm),
              const Text(
                'A backup is a consistent SQLite snapshot. Restoring closes '
                'the current database and reloads the application.',
              ),
              const SizedBox(height: AppSpacing.lg),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  FilledButton.icon(
                    onPressed: () => _backup(context, ref),
                    icon: const Icon(Icons.backup_outlined),
                    label: const Text('Create backup'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _restore(context, ref),
                    icon: const Icon(Icons.restore_outlined),
                    label: const Text('Restore backup'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        ZxCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Cloud readiness',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.sm),
              deviceId.when(
                loading: () => const Text('Loading device identity...'),
                error: (error, _) => Text('Device identity error: $error'),
                data: (id) => Text('Device ID: $id'),
              ),
              const SizedBox(height: AppSpacing.sm),
              pending.when(
                loading: () => const Text('Loading sync queue...'),
                error: (error, _) => Text('Sync queue error: $error'),
                data: (count) => Text('Pending sync changes: $count'),
              ),
              const SizedBox(height: AppSpacing.sm),
              const Text(
                'The local outbox, API contracts, authentication interface '
                'and conflict resolver are ready for a future cloud adapter.',
              ),
            ],
          ),
        ),
        const SizedBox(height: 40),
      ],
    );
  }

  Future<void> _backup(BuildContext context, WidgetRef ref) async {
    final location = await getSaveLocation(
      acceptedTypeGroups: const [
        XTypeGroup(label: 'SQLite database', extensions: ['sqlite']),
      ],
      suggestedName:
          'zaymax-${DateTime.now().toIso8601String().replaceAll(':', '-')}.sqlite',
    );
    if (location == null) return;
    try {
      final path = await ref
          .read(databaseMaintenanceServiceProvider)
          .backup(ref.read(appDatabaseProvider), location.path);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Backup created at $path')),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not create backup: $error')),
      );
    }
  }

  Future<void> _restore(BuildContext context, WidgetRef ref) async {
    final file = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(label: 'SQLite database', extensions: ['sqlite']),
      ],
    );
    if (file == null || !context.mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Restore database?'),
        content: const Text(
          'This replaces the current local database. Create a backup first '
          'if you need to keep the current data.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Restore'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await ref
          .read(databaseMaintenanceServiceProvider)
          .restore(ref.read(appDatabaseProvider), file.path);
      ref.invalidate(appDatabaseProvider);
      ref.invalidate(sessionControllerProvider);
      ref.invalidate(printerConfigurationProvider);
      if (!context.mounted) return;
      context.go('/dashboard');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Database restored.')),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not restore database: $error')),
      );
    }
  }
}

class _PrinterConfigurationCard extends ConsumerWidget {
  const _PrinterConfigurationCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final configuration = ref.watch(printerConfigurationProvider);
    return ZxCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Printer configuration',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: AppSpacing.sm),
          configuration.when(
            loading: () => const ZxLoading(),
            error: (error, _) => Text('Could not load printer: $error'),
            data: (config) => _PrinterConfigurationForm(config: config),
          ),
        ],
      ),
    );
  }
}

class _PrinterConfigurationForm extends ConsumerStatefulWidget {
  const _PrinterConfigurationForm({required this.config});

  final PrinterConfiguration config;

  @override
  ConsumerState<_PrinterConfigurationForm> createState() =>
      _PrinterConfigurationFormState();
}

class _PrinterConfigurationFormState
    extends ConsumerState<_PrinterConfigurationForm> {
  late final TextEditingController _labelWidth;
  late final TextEditingController _labelHeight;
  late final TextEditingController _receiptWidth;
  late final TextEditingController _receiptHeader;
  late final TextEditingController _receiptFooter;
  bool _showCustomer = true;
  bool _showCashier = true;

  @override
  void initState() {
    super.initState();
    _labelWidth =
        TextEditingController(text: widget.config.labelWidthMm.toString());
    _labelHeight =
        TextEditingController(text: widget.config.labelHeightMm.toString());
    _receiptWidth =
        TextEditingController(text: widget.config.receiptWidthMm.toString());
    _receiptHeader =
        TextEditingController(text: widget.config.receiptHeader ?? '');
    _receiptFooter =
        TextEditingController(text: widget.config.receiptFooter ?? '');
    _showCustomer = widget.config.showCustomer;
    _showCashier = widget.config.showCashier;
  }

  @override
  void dispose() {
    _labelWidth.dispose();
    _labelHeight.dispose();
    _receiptWidth.dispose();
    _receiptHeader.dispose();
    _receiptFooter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final printerName = widget.config.printerName;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          printerName == null || printerName.isEmpty
              ? 'No printer selected. The system print dialog will be used.'
              : 'Selected printer: $printerName',
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            OutlinedButton.icon(
              onPressed: _choosePrinter,
              icon: const Icon(Icons.print_outlined),
              label: const Text('Choose printer'),
            ),
            FilledButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.save_outlined),
              label: const Text('Save paper sizes'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _labelWidth,
                keyboardType: TextInputType.number,
                decoration:
                    const InputDecoration(labelText: 'Label width (mm)'),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: TextField(
                controller: _labelHeight,
                keyboardType: TextInputType.number,
                decoration:
                    const InputDecoration(labelText: 'Label height (mm)'),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: TextField(
                controller: _receiptWidth,
                keyboardType: TextInputType.number,
                decoration:
                    const InputDecoration(labelText: 'Receipt width (mm)'),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        TextField(
          controller: _receiptHeader,
          decoration: const InputDecoration(
            labelText: 'Receipt header (optional)',
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        TextField(
          controller: _receiptFooter,
          decoration: const InputDecoration(
            labelText: 'Receipt footer (optional)',
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.lg,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Switch(
                  value: _showCustomer,
                  onChanged: (value) =>
                      setState(() => _showCustomer = value),
                ),
                const Text('Show customer'),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Switch(
                  value: _showCashier,
                  onChanged: (value) =>
                      setState(() => _showCashier = value),
                ),
                const Text('Show cashier'),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _choosePrinter() async {
    try {
      final printer = await Printing.pickPrinter(context: context);
      if (printer == null || !mounted) return;
      await ref.read(printerConfigurationRepositoryProvider).save(
            widget.config.copyWith(
              printerUrl: printer.url,
              printerName: printer.name,
            ),
          );
      if (!mounted) return;
      ref.invalidate(printerConfigurationProvider);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not configure printer: $error')),
      );
    }
  }

  Future<void> _save() async {
    final labelWidth = double.tryParse(_labelWidth.text);
    final labelHeight = double.tryParse(_labelHeight.text);
    final receiptWidth = double.tryParse(_receiptWidth.text);
    if (labelWidth == null ||
        labelHeight == null ||
        receiptWidth == null ||
        labelWidth <= 0 ||
        labelHeight <= 0 ||
        receiptWidth <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Paper sizes must be positive numbers.')),
      );
      return;
    }
    try {
      await ref.read(printerConfigurationRepositoryProvider).save(
            widget.config.copyWith(
              labelWidthMm: labelWidth,
              labelHeightMm: labelHeight,
              receiptWidthMm: receiptWidth,
              receiptHeader: _receiptHeader.text.trim(),
              receiptFooter: _receiptFooter.text.trim(),
              showCustomer: _showCustomer,
              showCashier: _showCashier,
            ),
          );
      if (!mounted) return;
      ref.invalidate(printerConfigurationProvider);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save paper sizes: $error')),
      );
    }
  }
}
