import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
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
    final lastAutomaticBackup = ref.watch(lastAutomaticBackupProvider);

    return ListView(
      children: [
        const PageHeader(
          title: 'Maintenance',
          subtitle: 'Printer setup, database backup and cloud readiness.',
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
                'A backup is a consistent SQLite snapshot. Restoring first '
                'creates a safety backup of the current database.',
              ),
              const SizedBox(height: AppSpacing.sm),
              lastAutomaticBackup.when(
                loading: () =>
                    const Text('Checking automatic backup status...'),
                error: (error, _) =>
                    Text('Automatic backup status unavailable: $error'),
                data: (date) {
                  if (date == null ||
                      DateTime.now().difference(date) >=
                          const Duration(days: 1)) {
                    return const Text(
                      'Warning: no recent automatic database backup is available.',
                    );
                  }
                  return Text('Last automatic backup: ${date.toLocal()}');
                },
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
    final restorePhrase = TextEditingController();
    bool? confirmed;
    try {
      confirmed = await showDialog<bool>(
        context: context,
        builder: (_) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            title: const Text('Restore database?'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'This replaces the current local database. ZayMax will '
                  'create and keep a safety backup before restoring. Type '
                  'RESTORE to confirm.',
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: restorePhrase,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Type RESTORE to continue',
                  ),
                  onChanged: (_) => setDialogState(() {}),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: restorePhrase.text.trim() == 'RESTORE'
                    ? () => Navigator.pop(dialogContext, true)
                    : null,
                child: const Text('Restore'),
              ),
            ],
          ),
        ),
      );
    } finally {
      restorePhrase.dispose();
    }
    if (confirmed != true || !context.mounted) return;
    try {
      final safetyBackupPath = await ref
          .read(databaseMaintenanceServiceProvider)
          .restore(ref.read(appDatabaseProvider), file.path);
      ref.invalidate(appDatabaseProvider);
      ref.invalidate(sessionControllerProvider);
      ref.invalidate(printerConfigurationProvider);
      ref.invalidate(lastAutomaticBackupProvider);
      if (!context.mounted) return;
      context.go('/dashboard');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Database restored. Safety backup: $safetyBackupPath'),
        ),
      );
    } catch (error) {
      ref.invalidate(appDatabaseProvider);
      ref.invalidate(sessionControllerProvider);
      ref.invalidate(printerConfigurationProvider);
      ref.invalidate(lastAutomaticBackupProvider);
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
  late final TextEditingController _receiptMainMessage;
  late final TextEditingController _receiptFooter;
  late final TextEditingController _receiptAddress;
  late final TextEditingController _receiptPhone;
  late final TextEditingController _logoPath;
  late final TextEditingController _logoSize;
  String _timeFormat = '12';
  String _fontSize = 'normal';
  String _dividerStyle = 'dashed';
  String _headerAlign = 'center';
  bool _boldShopName = true;
  bool _showShopName = true;
  bool _showLogo = true;
  bool _showAddress = true;
  bool _showPhone = true;
  bool _showCustomer = true;
  bool _showCashier = true;
  bool _showDiscount = true;
  bool _showQr = false;

  @override
  void initState() {
    super.initState();
    _labelWidth =
        TextEditingController(text: widget.config.labelWidthMm.toString());
    _labelHeight =
        TextEditingController(text: widget.config.labelHeightMm.toString());
    _receiptWidth = TextEditingController(
      text: widget.config.receiptWidthMm.round().toString(),
    );
    _receiptHeader =
        TextEditingController(text: widget.config.receiptHeader ?? '');
    _receiptMainMessage =
        TextEditingController(text: widget.config.receiptMainMessage ?? '');
    _receiptFooter =
        TextEditingController(text: widget.config.receiptFooter ?? '');
    _receiptAddress =
        TextEditingController(text: widget.config.receiptAddress ?? '');
    _receiptPhone =
        TextEditingController(text: widget.config.receiptPhone ?? '');
    _logoPath = TextEditingController(text: widget.config.logoPath ?? '');
    _logoSize = TextEditingController(text: widget.config.logoSize.toString());
    _timeFormat = widget.config.timeFormat;
    _fontSize = widget.config.fontSize;
    _dividerStyle = widget.config.dividerStyle;
    _headerAlign = widget.config.headerAlign;
    _boldShopName = widget.config.boldShopName;
    _showShopName = widget.config.showShopName;
    _showLogo = widget.config.showLogo;
    _showAddress = widget.config.showAddress;
    _showPhone = widget.config.showPhone;
    _showCustomer = widget.config.showCustomer;
    _showCashier = widget.config.showCashier;
    _showDiscount = widget.config.showDiscount;
    _showQr = widget.config.showQr;
  }

  @override
  void dispose() {
    _labelWidth.dispose();
    _labelHeight.dispose();
    _receiptWidth.dispose();
    _receiptHeader.dispose();
    _receiptMainMessage.dispose();
    _receiptFooter.dispose();
    _receiptAddress.dispose();
    _receiptPhone.dispose();
    _logoPath.dispose();
    _logoSize.dispose();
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
              label: const Text('Save receipt settings'),
            ),
            OutlinedButton.icon(
              onPressed: _reset,
              icon: const Icon(Icons.restart_alt),
              label: const Text('Reset defaults'),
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
              child: DropdownButtonFormField<String>(
                initialValue: _receiptWidth.text,
                decoration:
                    const InputDecoration(labelText: 'Receipt paper width'),
                items: const [
                  DropdownMenuItem(value: '58', child: Text('58 mm')),
                  DropdownMenuItem(value: '80', child: Text('80 mm')),
                  DropdownMenuItem(value: '100', child: Text('100 mm')),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _receiptWidth.text = value);
                  }
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        TextField(
          controller: _receiptHeader,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            labelText: 'Receipt header (optional)',
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        TextField(
          controller: _receiptMainMessage,
          onChanged: (_) => setState(() {}),
          minLines: 2,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Main receipt message',
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        TextField(
          controller: _receiptFooter,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            labelText: 'Receipt footer (optional)',
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        TextField(
          controller: _receiptAddress,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            labelText: 'Shop address',
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        TextField(
          controller: _receiptPhone,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            labelText: 'Shop phone',
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _logoPath,
                readOnly: true,
                decoration: const InputDecoration(
                  labelText: 'Logo file',
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            OutlinedButton.icon(
              onPressed: _chooseLogo,
              icon: const Icon(Icons.image_outlined),
              label: const Text('Choose'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        TextField(
          controller: _logoSize,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Logo height (points)',
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.md,
          children: [
            SizedBox(
              width: 180,
              child: DropdownButtonFormField<String>(
                initialValue: _timeFormat,
                decoration: const InputDecoration(labelText: 'Time format'),
                items: const [
                  DropdownMenuItem(value: '12', child: Text('12-hour')),
                  DropdownMenuItem(value: '24', child: Text('24-hour')),
                ],
                onChanged: (value) =>
                    setState(() => _timeFormat = value ?? '12'),
              ),
            ),
            SizedBox(
              width: 180,
              child: DropdownButtonFormField<String>(
                initialValue: _fontSize,
                decoration: const InputDecoration(labelText: 'Font size'),
                items: const [
                  DropdownMenuItem(value: 'small', child: Text('Small')),
                  DropdownMenuItem(value: 'normal', child: Text('Normal')),
                  DropdownMenuItem(value: 'large', child: Text('Large')),
                ],
                onChanged: (value) =>
                    setState(() => _fontSize = value ?? 'normal'),
              ),
            ),
            SizedBox(
              width: 180,
              child: DropdownButtonFormField<String>(
                initialValue: _dividerStyle,
                decoration: const InputDecoration(labelText: 'Divider style'),
                items: const [
                  DropdownMenuItem(value: 'dashed', child: Text('Dashed')),
                  DropdownMenuItem(value: 'solid', child: Text('Solid')),
                  DropdownMenuItem(value: 'dotted', child: Text('Dotted')),
                  DropdownMenuItem(value: 'none', child: Text('None')),
                ],
                onChanged: (value) =>
                    setState(() => _dividerStyle = value ?? 'dashed'),
              ),
            ),
            SizedBox(
              width: 180,
              child: DropdownButtonFormField<String>(
                initialValue: _headerAlign,
                decoration: const InputDecoration(labelText: 'Header align'),
                items: const [
                  DropdownMenuItem(value: 'left', child: Text('Left')),
                  DropdownMenuItem(value: 'center', child: Text('Center')),
                  DropdownMenuItem(value: 'right', child: Text('Right')),
                ],
                onChanged: (value) =>
                    setState(() => _headerAlign = value ?? 'center'),
              ),
            ),
          ],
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
                  onChanged: (value) => setState(() => _showCustomer = value),
                ),
                const Text('Show customer'),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Switch(
                  value: _showLogo,
                  onChanged: (value) => setState(() => _showLogo = value),
                ),
                const Text('Show logo'),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Switch(
                  value: _showShopName,
                  onChanged: (value) => setState(() => _showShopName = value),
                ),
                const Text('Show shop name'),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Switch(
                  value: _boldShopName,
                  onChanged: (value) => setState(() => _boldShopName = value),
                ),
                const Text('Bold shop name'),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Switch(
                  value: _showAddress,
                  onChanged: (value) => setState(() => _showAddress = value),
                ),
                const Text('Show address'),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Switch(
                  value: _showPhone,
                  onChanged: (value) => setState(() => _showPhone = value),
                ),
                const Text('Show phone'),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Switch(
                  value: _showDiscount,
                  onChanged: (value) => setState(() => _showDiscount = value),
                ),
                const Text('Show discount'),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Switch(
                  value: _showQr,
                  onChanged: (value) => setState(() => _showQr = value),
                ),
                const Text('Show QR'),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Switch(
                  value: _showCashier,
                  onChanged: (value) => setState(() => _showCashier = value),
                ),
                const Text('Show cashier'),
              ],
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        _ReceiptPreview(
          header: _receiptHeader.text,
          mainMessage: _receiptMainMessage.text,
          footer: _receiptFooter.text,
          address: _receiptAddress.text,
          phone: _receiptPhone.text,
          showShopName: _showShopName,
          showLogo: _showLogo,
          showAddress: _showAddress,
          showPhone: _showPhone,
          showCustomer: _showCustomer,
          showCashier: _showCashier,
          showDiscount: _showDiscount,
          showQr: _showQr,
          fontSize: _fontSize,
          dividerStyle: _dividerStyle,
          headerAlign: _headerAlign,
          boldShopName: _boldShopName,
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
    final logoSize = double.tryParse(_logoSize.text);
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
    if (logoSize == null || logoSize <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Logo size must be positive.')),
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
              receiptMainMessage: _receiptMainMessage.text.trim(),
              receiptFooter: _receiptFooter.text.trim(),
              receiptAddress: _receiptAddress.text.trim(),
              receiptPhone: _receiptPhone.text.trim(),
              logoPath: _logoPath.text.trim(),
              logoSize: logoSize,
              timeFormat: _timeFormat,
              fontSize: _fontSize,
              dividerStyle: _dividerStyle,
              headerAlign: _headerAlign,
              boldShopName: _boldShopName,
              showShopName: _showShopName,
              showLogo: _showLogo,
              showAddress: _showAddress,
              showPhone: _showPhone,
              showCustomer: _showCustomer,
              showCashier: _showCashier,
              showDiscount: _showDiscount,
              showQr: _showQr,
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

  Future<void> _chooseLogo() async {
    final file = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(
          label: 'Images',
          extensions: ['png', 'jpg', 'jpeg'],
        ),
      ],
    );
    if (file != null) {
      setState(() => _logoPath.text = file.path);
    }
  }

  void _reset() {
    setState(() {
      _receiptWidth.text = '80';
      _receiptHeader.text = '';
      _receiptMainMessage.text = '';
      _receiptFooter.text = 'Thank you!';
      _receiptAddress.text = '';
      _receiptPhone.text = '';
      _logoPath.text = '';
      _logoSize.text = '60';
      _timeFormat = '12';
      _fontSize = 'small';
      _dividerStyle = 'solid';
      _headerAlign = 'center';
      _boldShopName = true;
      _showShopName = true;
      _showLogo = true;
      _showAddress = true;
      _showPhone = true;
      _showCustomer = true;
      _showCashier = true;
      _showDiscount = true;
      _showQr = false;
    });
  }
}

class _ReceiptPreview extends StatelessWidget {
  const _ReceiptPreview({
    required this.header,
    required this.mainMessage,
    required this.footer,
    required this.address,
    required this.phone,
    required this.showShopName,
    required this.showLogo,
    required this.showAddress,
    required this.showPhone,
    required this.showCustomer,
    required this.showCashier,
    required this.showDiscount,
    required this.showQr,
    required this.fontSize,
    required this.dividerStyle,
    required this.headerAlign,
    required this.boldShopName,
  });

  final String header;
  final String mainMessage;
  final String footer;
  final String address;
  final String phone;
  final bool showShopName;
  final bool showLogo;
  final bool showAddress;
  final bool showPhone;
  final bool showCustomer;
  final bool showCashier;
  final bool showDiscount;
  final bool showQr;
  final String fontSize;
  final String dividerStyle;
  final String headerAlign;
  final bool boldShopName;

  @override
  Widget build(BuildContext context) {
    final scale = fontSize == 'small'
        ? 0.85
        : fontSize == 'large'
            ? 1.15
            : 1.0;
    final align = headerAlign == 'left'
        ? TextAlign.left
        : headerAlign == 'right'
            ? TextAlign.right
            : TextAlign.center;
    final divider = dividerStyle == 'none'
        ? const SizedBox.shrink()
        : Text(
            switch (dividerStyle) {
              'dotted' => '................',
              'solid' => '================',
              _ => '----------------',
            },
            textAlign: TextAlign.center,
          );
    return ZxCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showLogo)
            const Center(child: Icon(Icons.image_outlined, size: 48)),
          if (showShopName)
            Text(
              'ZayMax Shop',
              textAlign: align,
              style: TextStyle(
                fontSize: 16 * scale,
                fontWeight: boldShopName ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          if (header.trim().isNotEmpty) Text(header, textAlign: align),
          if (showAddress && address.trim().isNotEmpty)
            Text(address, textAlign: align),
          if (showPhone && phone.trim().isNotEmpty)
            Text(phone, textAlign: align),
          const Text('Branch 1', textAlign: TextAlign.center),
          divider,
          const Text('Receipt: ZM-000001'),
          const Text('Date: 2026-12-14 10:30'),
          if (showCashier) const Text('Cashier: Demo User'),
          if (showCustomer) const Text('Customer: Walk-in'),
          if (mainMessage.trim().isNotEmpty) Text(mainMessage),
          divider,
          const Text('Coffee × 2                  2,000 Ks'),
          const Text('Subtotal                    2,000 Ks'),
          if (showDiscount) const Text('Discount                       100 Ks'),
          const Text('Total                       1,900 Ks'),
          divider,
          if (showQr) const Center(child: Icon(Icons.qr_code_2, size: 64)),
          if (footer.trim().isNotEmpty)
            Text(footer, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
