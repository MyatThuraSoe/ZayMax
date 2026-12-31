import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/entities/organization_settings_entities.dart';
import '../providers/organization_settings_providers.dart';

class SystemSettingsPage extends ConsumerWidget {
  const SystemSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final settings = ref.watch(organizationSettingsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: l10n.systemSettingsTitle,
          subtitle: l10n.systemSettingsSubtitle,
        ),
        const SizedBox(height: AppSpacing.lg),
        Expanded(
          child: settings.when(
            loading: () => const ZxLoading(),
            error: (error, _) => ZxEmptyState(
              title: 'Settings could not be loaded',
              message: '$error',
              icon: Icons.error_outline,
            ),
            data: (value) => ListView(
              children: [
                _SettingsGroup(
                  title: 'Cash drawer',
                  children: [
                    _SettingSwitch(
                      title: 'Shared cash drawer',
                      help:
                          'Allow any assigned cashier to operate one drawer per branch.',
                      value: value.sharedCashDrawer,
                      settingKey: OrgSettingKeys.sharedCashDrawer,
                    ),
                    _SettingSwitch(
                      title: 'Manager approval for shared drawer',
                      help:
                          'Require a manager password when a cashier opens the shared drawer.',
                      value: value.requireManagerApprovalSharedDrawer,
                      settingKey:
                          OrgSettingKeys.requireManagerApprovalSharedDrawer,
                    ),
                    _SettingSwitch(
                      title: 'Blind drawer close',
                      help:
                          'Hide the expected total while a cashier counts the drawer.',
                      value: value.blindDrawerClose,
                      settingKey: OrgSettingKeys.blindDrawerClose,
                    ),
                    _SettingSwitch(
                      title: 'Require an open shift for cash',
                      help:
                          'Cash payments are blocked until the cashier opens a shift.',
                      value: value.requireOpenShiftForCash,
                      settingKey: OrgSettingKeys.requireOpenShiftForCash,
                    ),
                    _SettingNumber(
                      title: 'Cash variance tolerance (minor units)',
                      help:
                          'A variance within this amount is accepted without an explanation.',
                      value: value.cashVarianceToleranceMinor,
                      settingKey: OrgSettingKeys.cashVarianceToleranceMinor,
                    ),
                  ],
                ),
                _SettingsGroup(
                  title: 'Discounts',
                  children: [
                    _SettingNumber(
                      title: 'Cashier discount cap (basis points)',
                      help:
                          '100 basis points equals 1 percent. Owners are exempt.',
                      value: value.discountMaxPercentCashierBp,
                      settingKey: OrgSettingKeys.discountMaxPercentCashierBp,
                      maximum: 10000,
                    ),
                    _SettingNumber(
                      title: 'Manager discount cap (basis points)',
                      help:
                          '100 basis points equals 1 percent. Owners are exempt.',
                      value: value.discountMaxPercentManagerBp,
                      settingKey: OrgSettingKeys.discountMaxPercentManagerBp,
                      maximum: 10000,
                    ),
                    ListTile(
                      leading: const Icon(Icons.info_outline),
                      title: Text(
                        'Cashiers up to ${value.discountMaxPercentCashierBp / 100}% · '
                        'Managers up to ${value.discountMaxPercentManagerBp / 100}%',
                      ),
                    ),
                  ],
                ),
                _SettingsGroup(
                  title: 'Stock counts',
                  children: [
                    _SettingNumber(
                      title: 'Auto-approve line value limit (minor units)',
                      help: 'Zero disables automatic line approval.',
                      value: value.stockCountAutoApproveLineValueMinor,
                      settingKey:
                          OrgSettingKeys.stockCountAutoApproveLineValueMinor,
                    ),
                    _SettingNumber(
                      title: 'Auto-approve sheet value limit (minor units)',
                      help: 'Zero disables automatic sheet approval.',
                      value: value.stockCountAutoApproveSheetValueMinor,
                      settingKey:
                          OrgSettingKeys.stockCountAutoApproveSheetValueMinor,
                    ),
                    _SettingNumber(
                      title: 'Auto-approve maximum lines',
                      help: 'Zero disables automatic approval by line count.',
                      value: value.stockCountAutoApproveMaxLines,
                      settingKey: OrgSettingKeys.stockCountAutoApproveMaxLines,
                    ),
                  ],
                ),
                _SettingsGroup(
                  title: 'Backup',
                  children: [
                    _SettingSwitch(
                      title: 'Automatic backups',
                      help:
                          'Create backups automatically on the schedule below.',
                      value: value.backupEnabled,
                      settingKey: OrgSettingKeys.backupEnabled,
                    ),
                    _SettingText(
                      title: 'Backup destination folder',
                      help:
                          'Leave empty for the default app backups folder. A USB or network path is allowed.',
                      value: value.backupDestination,
                      settingKey: OrgSettingKeys.backupDestination,
                    ),
                    _SettingSwitch(
                      title: 'Encrypt scheduled backups',
                      help:
                          'Seals automatic backups with the passphrase stored on this device.',
                      value: value.backupEncryptionEnabled,
                      settingKey: OrgSettingKeys.backupEncryptionEnabled,
                    ),
                    _SettingChoice(
                      title: 'Backup frequency',
                      help: 'Choose how often automatic backups are scheduled.',
                      value: value.backupFrequency,
                      settingKey: OrgSettingKeys.backupFrequency,
                      options: const {
                        'daily': 'Daily',
                        'weekly': 'Weekly',
                        'monthly': 'Monthly',
                      },
                    ),
                    _SettingText(
                      title: 'Backup time (24-hour HH:mm)',
                      help: 'Local time for the scheduled backup.',
                      value: value.backupTime,
                      settingKey: OrgSettingKeys.backupTime,
                    ),
                    _SettingNumber(
                      title: 'Backup retention count',
                      help: 'Keep between 3 and 500 automatic backups.',
                      value: value.backupRetentionCount,
                      settingKey: OrgSettingKeys.backupRetentionCount,
                      maximum: 500,
                    ),
                  ],
                ),
                _SettingsGroup(
                  title: 'Security',
                  children: [
                    _SettingNumber(
                      title: 'Idle lock (minutes)',
                      help: 'Zero disables the automatic idle lock.',
                      value: value.idleLockMinutes,
                      settingKey: OrgSettingKeys.idleLockMinutes,
                      maximum: 1440,
                    ),
                    const ListTile(
                      leading: Icon(Icons.info_outline),
                      title: Text(
                        'Employee lockout is active after five failed sign-in attempts.',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.md),
        child: ZxCard(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.lg,
                  0,
                ),
                child:
                    Text(title, style: Theme.of(context).textTheme.titleLarge),
              ),
              ...children,
            ],
          ),
        ),
      );
}

class _SettingSwitch extends ConsumerWidget {
  const _SettingSwitch({
    required this.title,
    required this.help,
    required this.value,
    required this.settingKey,
  });

  final String title;
  final String help;
  final bool value;
  final String settingKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SwitchListTile(
        title: Row(children: [Expanded(child: Text(title)), HelpTip(help)]),
        subtitle: Text(help),
        value: value,
        onChanged: (next) async {
          final result = await ref
              .read(organizationSettingsActionsProvider)
              .setBool(settingKey, next);
          if (!context.mounted) return;
          result.fold(
            (failure) => ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(failure.message))),
            (_) {},
          );
        },
      );
}

class _SettingChoice extends ConsumerWidget {
  const _SettingChoice({
    required this.title,
    required this.help,
    required this.value,
    required this.settingKey,
    required this.options,
  });

  final String title;
  final String help;
  final String value;
  final String settingKey;
  final Map<String, String> options;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ListTile(
        title: Row(children: [Expanded(child: Text(title)), HelpTip(help)]),
        subtitle: DropdownButtonFormField<String>(
          initialValue: value,
          items: [
            for (final option in options.entries)
              DropdownMenuItem(value: option.key, child: Text(option.value)),
          ],
          onChanged: (next) async {
            if (next == null || next == value) return;
            final result = await ref
                .read(organizationSettingsActionsProvider)
                .setString(settingKey, next);
            if (!context.mounted) return;
            result.fold(
              (failure) => ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text(failure.message))),
              (_) {},
            );
          },
        ),
      );
}

class _SettingText extends ConsumerStatefulWidget {
  const _SettingText({
    required this.title,
    required this.help,
    required this.value,
    required this.settingKey,
  });

  final String title;
  final String help;
  final String value;
  final String settingKey;

  @override
  ConsumerState<_SettingText> createState() => _SettingTextState();
}

class _SettingTextState extends ConsumerState<_SettingText> {
  late final TextEditingController _controller;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.value);
  }

  @override
  void didUpdateWidget(covariant _SettingText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_saving && oldWidget.value != widget.value) {
      _controller.text = widget.value;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final value = _controller.text.trim();
    if (value == widget.value || _saving) return;
    setState(() => _saving = true);
    final result = await ref
        .read(organizationSettingsActionsProvider)
        .setString(widget.settingKey, value);
    if (!mounted) return;
    setState(() => _saving = false);
    result.fold(
      (failure) {
        _controller.text = widget.value;
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      },
      (_) => ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Setting saved.'))),
    );
  }

  @override
  Widget build(BuildContext context) => ListTile(
        title: Row(
          children: [
            Expanded(child: Text(widget.title)),
            HelpTip(widget.help),
          ],
        ),
        subtitle: TextField(
          controller: _controller,
          enabled: !_saving,
          onSubmitted: (_) => _save(),
          onTapOutside: (_) => _save(),
          decoration: InputDecoration(helperText: widget.help),
        ),
      );
}

class _SettingNumber extends ConsumerStatefulWidget {
  const _SettingNumber({
    required this.title,
    required this.help,
    required this.value,
    required this.settingKey,
    this.maximum,
  });

  final String title;
  final String help;
  final int value;
  final String settingKey;
  final int? maximum;

  @override
  ConsumerState<_SettingNumber> createState() => _SettingNumberState();
}

class _SettingNumberState extends ConsumerState<_SettingNumber> {
  late final TextEditingController _controller;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: '${widget.value}');
  }

  @override
  void didUpdateWidget(covariant _SettingNumber oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_saving && oldWidget.value != widget.value) {
      _controller.text = '${widget.value}';
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final value = int.tryParse(_controller.text.trim());
    if (value == null ||
        value < 0 ||
        (widget.maximum != null && value > widget.maximum!)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.maximum == null
                ? 'Enter a whole number greater than or equal to zero.'
                : 'Enter a value between zero and ${widget.maximum}.',
          ),
        ),
      );
      _controller.text = '${widget.value}';
      return;
    }
    if (value == widget.value) return;
    setState(() => _saving = true);
    final result = await ref
        .read(organizationSettingsActionsProvider)
        .setInt(widget.settingKey, value);
    if (!mounted) return;
    setState(() => _saving = false);
    result.fold(
      (failure) {
        _controller.text = '${widget.value}';
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      },
      (_) => ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Setting saved.'))),
    );
  }

  @override
  Widget build(BuildContext context) => ListTile(
        title: Row(
          children: [
            Expanded(child: Text(widget.title)),
            HelpTip(widget.help),
          ],
        ),
        subtitle: TextField(
          controller: _controller,
          enabled: !_saving,
          keyboardType: TextInputType.number,
          onSubmitted: (_) => _save(),
          onTapOutside: (_) => _save(),
          decoration: InputDecoration(
            helperText: widget.help,
            suffixIcon: _saving
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : null,
          ),
        ),
      );
}
