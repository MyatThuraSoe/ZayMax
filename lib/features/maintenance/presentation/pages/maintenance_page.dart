import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:printing/printing.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/sync/providers/sync_providers.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../printing/domain/entities/printing_entities.dart';
import '../../../printing/presentation/providers/printing_providers.dart';
import '../../../settings/domain/entities/organization_settings_entities.dart';
import '../../../settings/presentation/providers/organization_settings_providers.dart';
import '../../data/automatic_backup_scheduler.dart';
import '../../data/backup_cipher.dart';
import '../../data/data_transfer_service.dart';
import '../../data/database_maintenance_service.dart';
import '../providers/maintenance_providers.dart';

String _formatDateTime(DateTime date) =>
    date.toLocal().toString().split('.').first;

String _formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

String _friendlyBackupError(
  AppLocalizations l10n,
  String? errorCode,
  String? error,
) {
  if (errorCode == AutomaticBackupScheduler.passphraseMissingErrorCode) {
    return l10n.backupPassphraseMissingError;
  }
  return error ?? errorCode ?? '';
}

void _bumpBrowser(WidgetRef ref) {
  ref.read(backupBrowserRevisionProvider.notifier).state++;
}

class MaintenancePage extends ConsumerWidget {
  const MaintenancePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final session = ref.watch(sessionControllerProvider);
    final deviceId = ref.watch(deviceIdProvider);
    final pending = ref.watch(
      pendingSyncCountProvider(session.business?.id),
    );
    final canManage = session.can(ZxPermission.manageSettings.code);

    return ListView(
      children: [
        PageHeader(
          title: l10n.navMaintenance,
          subtitle: l10n.maintenanceSubtitle,
        ),
        const SizedBox(height: AppSpacing.lg),
        _BackupStatusCard(canManage: canManage),
        const SizedBox(height: AppSpacing.lg),
        _BackupScheduleCard(canManage: canManage),
        const SizedBox(height: AppSpacing.lg),
        _ManualBackupCard(canManage: canManage),
        const SizedBox(height: AppSpacing.lg),
        _BackupBrowserCard(canManage: canManage),
        const SizedBox(height: AppSpacing.lg),
        _JsonTransferCard(canManage: canManage),
        const SizedBox(height: AppSpacing.lg),
        const _PrinterConfigurationCard(),
        const SizedBox(height: AppSpacing.lg),
        ZxCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.cloudReadiness,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.sm),
              deviceId.when(
                loading: () => Text(l10n.loadingDeviceIdentity),
                error: (error, _) => Text(l10n.deviceIdentityError('$error')),
                data: (id) => Text(l10n.deviceId(id)),
              ),
              const SizedBox(height: AppSpacing.sm),
              pending.when(
                loading: () => Text(l10n.loadingSyncQueue),
                error: (error, _) => Text(l10n.syncQueueError('$error')),
                data: (count) => Text(l10n.pendingSyncChanges('$count')),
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
}

class _BackupStatusCard extends ConsumerWidget {
  const _BackupStatusCard({required this.canManage});

  final bool canManage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final metadata = ref.watch(backupMetadataProvider);
    final passphrase = ref.watch(backupPassphraseConfiguredProvider);
    final settings = ref.watch(organizationSettingsProvider).value ??
        OrganizationSettings.defaults;
    final lastAutomaticBackup = ref.watch(lastAutomaticBackupProvider);
    final organizationId = ref.watch(sessionControllerProvider).business?.id;

    return ZxCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.backupStatusTitle,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              HelpTip(l10n.backupEnabledHelp),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.backupEnabledLabel),
            subtitle: Text(l10n.backupEnabledHelp),
            value: settings.backupEnabled,
            onChanged: canManage
                ? (next) => _saveBool(
                      context,
                      ref,
                      OrgSettingKeys.backupEnabled,
                      next,
                    )
                : null,
          ),
          const Divider(),
          metadata.when(
            loading: () => const ZxLoading(),
            error: (error, _) => Text(l10n.backupStatusUnavailable('$error')),
            data: (row) {
              final lastSuccess = row?.lastSuccessAt;
              final lastAttempt = row?.lastAttemptAt;
              final lastError = row?.lastError;
              final nextDue = row?.nextDueAt;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.backupLastSuccess(
                      lastSuccess == null
                          ? l10n.backupNever
                          : _formatDateTime(lastSuccess),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    l10n.backupLastAttempt(
                      lastAttempt == null
                          ? l10n.backupNever
                          : _formatDateTime(lastAttempt),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  if (lastError != null && lastError.isNotEmpty) ...[
                    Text(
                      l10n.backupLastError(
                        lastError ==
                                AutomaticBackupScheduler
                                    .passphraseMissingErrorCode
                            ? l10n.backupPassphraseMissingError
                            : lastError,
                      ),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                  ],
                  Text(
                    !settings.backupEnabled
                        ? l10n.backupNotScheduled
                        : nextDue == null
                            ? l10n.backupNextDue(l10n.backupNever)
                            : l10n.backupNextDue(_formatDateTime(nextDue)),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  lastAutomaticBackup.maybeWhen(
                    data: (date) {
                      if (!settings.backupEnabled) {
                        return const SizedBox.shrink();
                      }
                      if (date == null ||
                          DateTime.now().difference(date) >=
                              const Duration(days: 1)) {
                        return Text(
                          l10n.noRecentBackup,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        );
                      }
                      return Text(
                        l10n.lastAutomaticBackup(
                          _formatDateTime(date),
                        ),
                      );
                    },
                    orElse: () => const SizedBox.shrink(),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: AppSpacing.md),
          const Divider(),
          const SizedBox(height: AppSpacing.sm),
          passphrase.when(
            loading: () => const ZxLoading(),
            error: (error, _) => Text('$error'),
            data: (configured) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  configured
                      ? l10n.backupPassphraseConfigured
                      : l10n.backupPassphraseNotConfigured,
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    if (canManage)
                      OutlinedButton.icon(
                        onPressed: organizationId == null
                            ? null
                            : () =>
                                _setPassphrase(context, ref, organizationId),
                        icon: const Icon(Icons.key_outlined),
                        label: Text(
                          configured
                              ? l10n.backupPassphraseChange
                              : l10n.backupPassphraseSet,
                        ),
                      ),
                    if (canManage && configured)
                      TextButton.icon(
                        onPressed: organizationId == null
                            ? null
                            : () =>
                                _clearPassphrase(context, ref, organizationId),
                        icon: const Icon(Icons.key_off_outlined),
                        label: Text(l10n.backupPassphraseClear),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: canManage ? () => _runBackupNow(context, ref) : null,
              icon: const Icon(Icons.play_arrow_outlined),
              label: Text(l10n.backupRunNow),
            ),
          ),
        ],
      ),
    );
  }
}

class _BackupScheduleCard extends ConsumerWidget {
  const _BackupScheduleCard({required this.canManage});

  final bool canManage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final settingsAsync = ref.watch(organizationSettingsProvider);
    return ZxCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.backupScheduleTitle,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: AppSpacing.sm),
          settingsAsync.when(
            loading: () => const ZxLoading(),
            error: (error, _) => Text('$error'),
            data: (settings) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Row(
                    children: [
                      Expanded(child: Text(l10n.backupFrequencyLabel)),
                      const HelpTip(
                        'Daily, weekly or monthly automatic backup schedule.',
                      ),
                    ],
                  ),
                  subtitle: DropdownButtonFormField<String>(
                    initialValue: settings.backupFrequency,
                    items: [
                      DropdownMenuItem(
                        value: 'daily',
                        child: Text(l10n.backupFrequencyDaily),
                      ),
                      DropdownMenuItem(
                        value: 'weekly',
                        child: Text(l10n.backupFrequencyWeekly),
                      ),
                      DropdownMenuItem(
                        value: 'monthly',
                        child: Text(l10n.backupFrequencyMonthly),
                      ),
                    ],
                    onChanged: canManage
                        ? (next) {
                            if (next == null ||
                                next == settings.backupFrequency) {
                              return;
                            }
                            _saveString(
                              context,
                              ref,
                              OrgSettingKeys.backupFrequency,
                              next,
                            );
                          }
                        : null,
                  ),
                ),
                _SettingField(
                  title: l10n.backupTimeLabel,
                  help: l10n.backupTimeLabel,
                  value: settings.backupTime,
                  settingKey: OrgSettingKeys.backupTime,
                  enabled: canManage,
                ),
                _SettingField(
                  title: l10n.backupRetentionLabel,
                  help: l10n.backupRetentionLabel,
                  value: '${settings.backupRetentionCount}',
                  settingKey: OrgSettingKeys.backupRetentionCount,
                  enabled: canManage,
                  isInt: true,
                  minimum: 3,
                  maximum: 500,
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(l10n.backupDestinationLabel),
                              ),
                              const HelpTip(
                                'Folder where backups are written. It may be a '
                                'USB or network path; no internet is required.',
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            settings.backupDestination.trim().isEmpty
                                ? l10n.backupDestinationDefault
                                : settings.backupDestination,
                          ),
                        ],
                      ),
                    ),
                    Wrap(
                      spacing: AppSpacing.xs,
                      children: [
                        OutlinedButton.icon(
                          onPressed: canManage
                              ? () => _chooseDestination(context, ref)
                              : null,
                          icon: const Icon(Icons.folder_outlined),
                          label: Text(l10n.backupDestinationChoose),
                        ),
                        if (settings.backupDestination.trim().isNotEmpty)
                          TextButton(
                            onPressed: canManage
                                ? () => _saveString(
                                      context,
                                      ref,
                                      OrgSettingKeys.backupDestination,
                                      '',
                                    )
                                : null,
                            child: Text(l10n.backupDestinationClear),
                          ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Row(
                    children: [
                      Expanded(child: Text(l10n.backupEncryptionLabel)),
                      HelpTip(l10n.backupEncryptionHelp),
                    ],
                  ),
                  subtitle: Text(l10n.backupEncryptionHelp),
                  value: settings.backupEncryptionEnabled,
                  onChanged: canManage
                      ? (next) => _saveBool(
                            context,
                            ref,
                            OrgSettingKeys.backupEncryptionEnabled,
                            next,
                          )
                      : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingField extends ConsumerStatefulWidget {
  const _SettingField({
    required this.title,
    required this.help,
    required this.value,
    required this.settingKey,
    required this.enabled,
    this.isInt = false,
    this.minimum,
    this.maximum,
  });

  final String title;
  final String help;
  final String value;
  final String settingKey;
  final bool enabled;
  final bool isInt;
  final int? minimum;
  final int? maximum;

  @override
  ConsumerState<_SettingField> createState() => _SettingFieldState();
}

class _SettingFieldState extends ConsumerState<_SettingField> {
  late final TextEditingController _controller;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.value);
  }

  @override
  void didUpdateWidget(covariant _SettingField oldWidget) {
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
    if (_saving || !widget.enabled) return;
    final raw = _controller.text.trim();
    if (raw == widget.value) return;
    if (widget.isInt) {
      final value = int.tryParse(raw);
      final min = widget.minimum ?? 0;
      final max = widget.maximum;
      if (value == null || value < min || (max != null && value > max)) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              max == null
                  ? 'Enter a whole number greater than or equal to $min.'
                  : 'Enter a value between $min and $max.',
            ),
          ),
        );
        _controller.text = widget.value;
        return;
      }
      setState(() => _saving = true);
      final result = await ref
          .read(organizationSettingsActionsProvider)
          .setInt(widget.settingKey, value);
      if (!mounted) return;
      setState(() => _saving = false);
      result.fold(
        (failure) {
          _controller.text = widget.value;
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(failure.message)));
        },
        (_) => _afterSettingSaved(ref),
      );
      return;
    }
    setState(() => _saving = true);
    final result = await ref
        .read(organizationSettingsActionsProvider)
        .setString(widget.settingKey, raw);
    if (!mounted) return;
    setState(() => _saving = false);
    result.fold(
      (failure) {
        _controller.text = widget.value;
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      },
      (_) => _afterSettingSaved(ref),
    );
  }

  void _afterSettingSaved(WidgetRef ref) {
    ref.invalidate(lastAutomaticBackupProvider);
    _bumpBrowser(ref);
  }

  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: EdgeInsets.zero,
        title: Row(
          children: [
            Expanded(child: Text(widget.title)),
            HelpTip(widget.help),
          ],
        ),
        subtitle: TextField(
          controller: _controller,
          enabled: widget.enabled && !_saving,
          keyboardType:
              widget.isInt ? TextInputType.number : TextInputType.datetime,
          onSubmitted: (_) => _save(),
          onTapOutside: (_) => _save(),
          decoration: InputDecoration(helperText: widget.help),
        ),
      );
}

Future<void> _saveBool(
  BuildContext context,
  WidgetRef ref,
  String key,
  bool value,
) async {
  final result =
      await ref.read(organizationSettingsActionsProvider).setBool(key, value);
  if (!context.mounted) return;
  result.fold(
    (failure) => ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(failure.message))),
    (_) {
      ref.invalidate(lastAutomaticBackupProvider);
      _bumpBrowser(ref);
    },
  );
}

Future<void> _saveString(
  BuildContext context,
  WidgetRef ref,
  String key,
  String value,
) async {
  final result =
      await ref.read(organizationSettingsActionsProvider).setString(key, value);
  if (!context.mounted) return;
  result.fold(
    (failure) => ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(failure.message))),
    (_) {
      ref.invalidate(lastAutomaticBackupProvider);
      _bumpBrowser(ref);
    },
  );
}

Future<void> _chooseDestination(BuildContext context, WidgetRef ref) async {
  final selected = await getDirectoryPath();
  if (selected == null || !context.mounted) return;
  await _saveString(context, ref, OrgSettingKeys.backupDestination, selected);
}

Future<void> _runBackupNow(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context)!;
  final scheduler = ref.read(automaticBackupSchedulerProvider);
  final outcome = await scheduler.runNow();
  if (!context.mounted) return;
  ref.invalidate(backupMetadataProvider);
  ref.invalidate(lastAutomaticBackupProvider);
  _bumpBrowser(ref);
  final message = outcome.succeeded
      ? l10n.backupRunNowSuccess(outcome.path ?? '')
      : l10n.backupRunNowFailed(
          _friendlyBackupError(l10n, outcome.errorCode, outcome.error),
        );
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message)),
  );
}

Future<void> _setPassphrase(
  BuildContext context,
  WidgetRef ref,
  String organizationId,
) async {
  final l10n = AppLocalizations.of(context)!;
  final first = TextEditingController();
  final second = TextEditingController();
  String? errorText;
  try {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(l10n.backupPassphraseDialogTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.backupEncryptionHelp),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: first,
                autofocus: true,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: l10n.backupPassphraseField,
                  errorText: errorText,
                ),
                onChanged: (_) => setDialogState(() => errorText = null),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: second,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: l10n.backupPassphraseConfirmField,
                ),
                onSubmitted: (_) => setDialogState(() {}),
                onChanged: (_) => setDialogState(() {}),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () {
                final a = first.text.trim();
                final b = second.text.trim();
                if (a.length < 8) {
                  setDialogState(
                    () => errorText = l10n.backupPassphraseTooShort,
                  );
                  return;
                }
                if (a != b) {
                  setDialogState(
                    () => errorText = l10n.backupPassphraseMismatch,
                  );
                  return;
                }
                Navigator.pop(dialogContext, true);
              },
              child: Text(l10n.save),
            ),
          ],
        ),
      ),
    );
    if (saved == true) {
      await ref.read(backupPassphraseStoreProvider).write(
            ref.read(appDatabaseProvider),
            organizationId,
            first.text.trim(),
          );
      ref.invalidate(backupPassphraseConfiguredProvider);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.backupPassphraseSaved)),
      );
    }
  } finally {
    first.dispose();
    second.dispose();
  }
}

Future<void> _clearPassphrase(
  BuildContext context,
  WidgetRef ref,
  String organizationId,
) async {
  final l10n = AppLocalizations.of(context)!;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(l10n.backupPassphraseClear),
      content: Text(l10n.backupPassphraseClearConfirm),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(l10n.backupPassphraseClear),
        ),
      ],
    ),
  );
  if (confirmed != true) return;
  await ref.read(backupPassphraseStoreProvider).clear(
        ref.read(appDatabaseProvider),
        organizationId,
      );
  ref.invalidate(backupPassphraseConfiguredProvider);
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(l10n.backupPassphraseCleared)),
  );
}

class _ManualBackupCard extends ConsumerWidget {
  const _ManualBackupCard({required this.canManage});

  final bool canManage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    return ZxCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.backupRestore,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(l10n.backupDescription),
          const SizedBox(height: AppSpacing.lg),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              FilledButton.icon(
                onPressed: canManage ? () => _backup(context, ref) : null,
                icon: const Icon(Icons.backup_outlined),
                label: Text(l10n.createBackup),
              ),
              OutlinedButton.icon(
                onPressed: canManage ? () => _pickRestore(context, ref) : null,
                icon: const Icon(Icons.restore_outlined),
                label: Text(l10n.restoreBackup),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Future<({bool cancelled, String passphrase})> _askOptionalPassphrase(
  BuildContext context,
) async {
  final l10n = AppLocalizations.of(context)!;
  final controller = TextEditingController();
  try {
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.manualBackupPassphraseTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.manualBackupPassphraseHelp),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: controller,
              autofocus: true,
              obscureText: true,
              decoration: InputDecoration(
                labelText: l10n.backupPassphraseField,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: Text(l10n.continueAction),
          ),
        ],
      ),
    );
    if (result == null) return (cancelled: true, passphrase: '');
    return (cancelled: false, passphrase: result);
  } finally {
    controller.dispose();
  }
}

Future<void> _backup(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context)!;
  final answer = await _askOptionalPassphrase(context);
  if (answer.cancelled || !context.mounted) return;
  final passphrase = answer.passphrase;
  final sealed = passphrase.isNotEmpty;
  final stamp = DateTime.now()
      .toIso8601String()
      .replaceAll(':', '-')
      .replaceAll('.', '-');
  final extension =
      sealed ? DatabaseMaintenanceService.encryptedExtension : '.sqlite';
  final location = await getSaveLocation(
    acceptedTypeGroups: [
      XTypeGroup(
        label: l10n.backupSqliteFileType,
        extensions: [extension.substring(1)],
      ),
    ],
    suggestedName: 'zaymax-$stamp$extension',
  );
  if (location == null || !context.mounted) return;
  try {
    final path = await ref.read(databaseMaintenanceServiceProvider).backup(
          ref.read(appDatabaseProvider),
          location.path,
          passphrase: sealed ? passphrase : null,
        );
    if (!context.mounted) return;
    _bumpBrowser(ref);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.backupCreatedAt(path))),
    );
  } catch (error) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.backupCreateError('$error'))),
    );
  }
}

Future<void> _pickRestore(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context)!;
  final file = await openFile(
    acceptedTypeGroups: [
      XTypeGroup(
        label: l10n.backupSqliteFileType,
        extensions: const ['sqlite', 'sqlite3', 'db', 'zmxenc'],
      ),
    ],
  );
  if (file == null || !context.mounted) return;
  await _restoreFromPath(context, ref, file.path);
}

Future<bool?> _confirmRestore(BuildContext context) async {
  final l10n = AppLocalizations.of(context)!;
  final restorePhrase = TextEditingController();
  try {
    return await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(l10n.restoreDatabasePrompt),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.restoreDatabaseWarning),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: restorePhrase,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: l10n.typeRestoreToContinue,
                ),
                onChanged: (_) => setDialogState(() {}),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: restorePhrase.text.trim() == 'RESTORE'
                  ? () => Navigator.pop(dialogContext, true)
                  : null,
              child: Text(l10n.restoreBackup),
            ),
          ],
        ),
      ),
    );
  } finally {
    restorePhrase.dispose();
  }
}

Future<String?> _promptSealedPassphrase(
  BuildContext context, {
  required String title,
  required String message,
}) async {
  final l10n = AppLocalizations.of(context)!;
  final controller = TextEditingController();
  try {
    return await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(message),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: controller,
              autofocus: true,
              obscureText: true,
              decoration: InputDecoration(
                labelText: l10n.backupPassphraseField,
              ),
              onSubmitted: (value) {
                if (value.trim().isNotEmpty) {
                  Navigator.pop(dialogContext, value.trim());
                }
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () {
              final value = controller.text.trim();
              if (value.isNotEmpty) Navigator.pop(dialogContext, value);
            },
            child: Text(l10n.continueAction),
          ),
        ],
      ),
    );
  } finally {
    controller.dispose();
  }
}

void _invalidateAfterRestore(WidgetRef ref) {
  ref.invalidate(appDatabaseProvider);
  ref.invalidate(sessionControllerProvider);
  ref.invalidate(printerConfigurationProvider);
  ref.invalidate(lastAutomaticBackupProvider);
  ref.invalidate(backupMetadataProvider);
  ref.invalidate(backupPassphraseConfiguredProvider);
  ref.invalidate(organizationSettingsProvider);
  ref.invalidate(backupBrowserRevisionProvider);
}

Future<void> _restoreFromPath(
  BuildContext context,
  WidgetRef ref,
  String path,
) async {
  final l10n = AppLocalizations.of(context)!;
  final service = ref.read(databaseMaintenanceServiceProvider);
  final sealed = await service.isSealedFile(path);
  if (!context.mounted) return;
  final confirmed = await _confirmRestore(context);
  if (confirmed != true || !context.mounted) return;
  var passphrase = '';
  if (sealed) {
    final entered = await _promptSealedPassphrase(
      context,
      title: l10n.restorePassphraseTitle,
      message: l10n.restorePassphrasePrompt,
    );
    if (entered == null || !context.mounted) return;
    passphrase = entered;
  }
  try {
    final safetyBackupPath = await service.restore(
      ref.read(appDatabaseProvider),
      path,
      passphrase: sealed ? passphrase : null,
    );
    _invalidateAfterRestore(ref);
    if (!context.mounted) return;
    context.go('/dashboard');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${l10n.restoreDone} ${l10n.backupCreatedAt(safetyBackupPath)}',
        ),
      ),
    );
  } on BackupPassphraseException {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.restoreWrongPassphrase)),
    );
  } on BackupPassphraseRequiredException {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.restorePassphrasePrompt)),
    );
  } catch (error) {
    _invalidateAfterRestore(ref);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.restoreDatabaseError('$error'))),
    );
  }
}

class _BackupBrowserCard extends ConsumerWidget {
  const _BackupBrowserCard({required this.canManage});

  final bool canManage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final backups = ref.watch(backupBrowserProvider);
    return ZxCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.backupBrowserTitle,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              const HelpTip(
                'Backups in the configured destination folder. Automatic '
                'backups keep only the newest files allowed by retention.',
              ),
              IconButton(
                tooltip: l10n.backupBrowserRefresh,
                onPressed: () {
                  _bumpBrowser(ref);
                  ref.invalidate(backupBrowserProvider);
                },
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          backups.when(
            loading: () => const ZxLoading(),
            error: (error, _) => ZxEmptyState(
              title: l10n.backupBrowserTitle,
              message: '$error',
              icon: Icons.error_outline,
            ),
            data: (files) {
              if (files.isEmpty) {
                return Text(l10n.backupBrowserEmpty);
              }
              return Column(
                children: [
                  for (final file in files)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(file.name),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${_formatBytes(file.sizeBytes)} · '
                            '${_formatDateTime(file.createdAt)}',
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Wrap(
                            spacing: AppSpacing.xs,
                            runSpacing: AppSpacing.xs,
                            children: [
                              _Tag(
                                label: file.kind == BackupFileKind.json
                                    ? l10n.backupKindJson
                                    : l10n.backupKindDatabase,
                              ),
                              _Tag(
                                label: file.source == BackupFileSource.automatic
                                    ? l10n.backupSourceAutomatic
                                    : l10n.backupSourceManual,
                              ),
                              if (file.sealed)
                                _Tag(
                                  label: l10n.backupSealedBadge,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                            ],
                          ),
                        ],
                      ),
                      trailing: Wrap(
                        spacing: AppSpacing.xs,
                        children: [
                          if (canManage && file.kind == BackupFileKind.database)
                            TextButton(
                              onPressed: () =>
                                  _restoreFromPath(context, ref, file.path),
                              child: Text(l10n.backupBrowserRestore),
                            ),
                          if (canManage)
                            TextButton(
                              style: TextButton.styleFrom(
                                foregroundColor:
                                    Theme.of(context).colorScheme.error,
                              ),
                              onPressed: () =>
                                  _deleteBackup(context, ref, file),
                              child: Text(l10n.backupBrowserDelete),
                            ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.label, this.color});

  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final effective = color ?? Theme.of(context).colorScheme.outline;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        border: Border.all(color: effective),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: effective,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}

Future<void> _deleteBackup(
  BuildContext context,
  WidgetRef ref,
  BackupFileInfo file,
) async {
  final l10n = AppLocalizations.of(context)!;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(l10n.backupBrowserDeleteTitle),
      content: Text(l10n.backupBrowserDeleteConfirm(file.name)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(dialogContext).colorScheme.error,
          ),
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(l10n.backupBrowserDelete),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  try {
    await ref.read(databaseMaintenanceServiceProvider).deleteBackup(file.path);
    if (!context.mounted) return;
    _bumpBrowser(ref);
    ref.invalidate(lastAutomaticBackupProvider);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.backupBrowserDeleted)),
    );
  } catch (error) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.backupRunNowFailed('$error'))),
    );
  }
}

class _JsonTransferCard extends ConsumerWidget {
  const _JsonTransferCard({required this.canManage});

  final bool canManage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    return ZxCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.jsonExportTitle,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              const HelpTip(
                'JSON exports are readable and portable. Merge is safe and '
                'idempotent; Replace wipes this business first.',
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(l10n.jsonExportDescription),
          const SizedBox(height: AppSpacing.lg),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              OutlinedButton.icon(
                onPressed: canManage ? () => _exportJson(context, ref) : null,
                icon: const Icon(Icons.file_download_outlined),
                label: Text(l10n.jsonExportAction),
              ),
              OutlinedButton.icon(
                onPressed: canManage ? () => _importJson(context, ref) : null,
                icon: const Icon(Icons.file_upload_outlined),
                label: Text(l10n.jsonImportAction),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Future<void> _exportJson(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context)!;
  final session = ref.read(sessionControllerProvider);
  final organizationId = session.business?.id;
  if (organizationId == null) return;
  final location = await getSaveLocation(
    acceptedTypeGroups: [
      XTypeGroup(label: l10n.backupJsonFileType, extensions: const ['json']),
    ],
    suggestedName: defaultJsonBackupFileName(DateTime.now()),
  );
  if (location == null || !context.mounted) return;
  try {
    final transfer = ref.read(dataTransferServiceProvider);
    final envelope = await transfer.buildExport(organizationId);
    final file = File(location.path);
    await file.parent.create(recursive: true);
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert(envelope.toJson()),
      flush: true,
    );
    if (!context.mounted) return;
    _bumpBrowser(ref);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(l10n.jsonExportDone(envelope.totalRows, file.path)),
      ),
    );
  } catch (error) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.jsonExportError('$error'))),
    );
  }
}

Future<void> _importJson(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context)!;
  final session = ref.read(sessionControllerProvider);
  final organizationId = session.business?.id;
  final userId = session.user?.id;
  if (organizationId == null || userId == null) return;
  final file = await openFile(
    acceptedTypeGroups: [
      XTypeGroup(label: l10n.backupJsonFileType, extensions: const ['json']),
    ],
  );
  if (file == null || !context.mounted) return;
  DataExportEnvelope envelope;
  try {
    envelope = await ref.read(dataTransferServiceProvider).readFile(file.path);
  } catch (error) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.jsonImportInvalid('$error'))),
    );
    return;
  }
  if (!context.mounted) return;
  final mode = await showDialog<DataImportMode>(
    context: context,
    builder: (_) => _ImportPreviewDialog(
      envelope: envelope,
      currentOrganizationId: organizationId,
    ),
  );
  if (mode == null || !context.mounted) return;
  final result = await ref.read(dataTransferServiceProvider).importEnvelope(
        organizationId: organizationId,
        userId: userId,
        envelope: envelope,
        mode: mode,
      );
  if (!context.mounted) return;
  result.fold(
    (failure) => ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.jsonImportFailed(failure.message))),
    ),
    (imported) {
      ref.invalidate(organizationSettingsProvider);
      ref.invalidate(lastAutomaticBackupProvider);
      ref.invalidate(backupMetadataProvider);
      _bumpBrowser(ref);
      final details = [
        for (final entry in imported.appliedCounts.entries)
          if (entry.value > 0) '${entry.key}: ${entry.value}',
      ].join(', ');
      final modeLabel = imported.mode == DataImportMode.merge
          ? l10n.jsonImportModeMerge
          : l10n.jsonImportModeReplace;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            details.isEmpty
                ? l10n.jsonImportDone(
                    modeLabel,
                    imported.totalApplied,
                    imported.totalSkipped,
                  )
                : '${l10n.jsonImportDone(modeLabel, imported.totalApplied, imported.totalSkipped)} '
                    '${l10n.jsonImportAppliedDetails(details)}',
          ),
        ),
      );
    },
  );
}

class _ImportPreviewDialog extends StatefulWidget {
  const _ImportPreviewDialog({
    required this.envelope,
    required this.currentOrganizationId,
  });

  final DataExportEnvelope envelope;
  final String currentOrganizationId;

  @override
  State<_ImportPreviewDialog> createState() => _ImportPreviewDialogState();
}

class _ImportPreviewDialogState extends State<_ImportPreviewDialog> {
  DataImportMode _mode = DataImportMode.merge;
  bool _sameBusiness = false;
  bool _irreversible = false;
  final TextEditingController _replaceController = TextEditingController();

  bool get _sameOrganization =>
      widget.envelope.organizationId == widget.currentOrganizationId;

  @override
  void dispose() {
    _replaceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final envelope = widget.envelope;
    final canImport = _sameOrganization || _sameBusiness;
    final nonEmptyCounts = {
      for (final entry in envelope.entityCounts.entries)
        if (entry.value > 0) entry.key: entry.value,
    };
    final replaceReady = _irreversible &&
        _replaceController.text.trim() == 'REPLACE' &&
        canImport;
    final confirmed = _mode == DataImportMode.merge ? canImport : replaceReady;

    return AlertDialog(
      title: Text(l10n.jsonImportPreviewTitle),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.jsonImportExportedAt(_formatDateTime(envelope.exportedAt)),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(l10n.jsonImportOrganization(envelope.organizationId)),
              const SizedBox(height: AppSpacing.xs),
              Text(
                l10n.jsonImportTotalRows(envelope.totalRows),
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  for (final entry in nonEmptyCounts.entries)
                    _Tag(label: '${entry.key}: ${entry.value}'),
                ],
              ),
              if (!_sameOrganization) ...[
                const SizedBox(height: AppSpacing.md),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: Theme.of(context)
                        .colorScheme
                        .errorContainer
                        .withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(l10n.jsonImportDifferentBusiness),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _sameBusiness,
                  onChanged: (value) =>
                      setState(() => _sameBusiness = value ?? false),
                  title: Text(l10n.jsonImportSameBusiness),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              RadioGroup<DataImportMode>(
                groupValue: _mode,
                onChanged: (value) {
                  if (value != null) setState(() => _mode = value);
                },
                child: Column(
                  children: [
                    RadioListTile<DataImportMode>(
                      contentPadding: EdgeInsets.zero,
                      value: DataImportMode.merge,
                      title: Text(l10n.jsonImportModeMerge),
                      subtitle: Text(l10n.jsonImportMergeHelp),
                    ),
                    RadioListTile<DataImportMode>(
                      contentPadding: EdgeInsets.zero,
                      value: DataImportMode.replace,
                      title: Text(
                        l10n.jsonImportModeReplace,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                      subtitle: Text(l10n.jsonImportReplaceHelp),
                    ),
                  ],
                ),
              ),
              if (_mode == DataImportMode.replace) ...[
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _irreversible,
                  onChanged: (value) =>
                      setState(() => _irreversible = value ?? false),
                  title: Text(l10n.jsonImportReplaceCheckbox),
                ),
                TextField(
                  controller: _replaceController,
                  decoration: InputDecoration(
                    labelText: l10n.jsonImportReplaceType,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          style: _mode == DataImportMode.replace
              ? FilledButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.error,
                )
              : null,
          onPressed: confirmed ? () => Navigator.pop(context, _mode) : null,
          child: Text(l10n.jsonImportConfirm),
        ),
      ],
    );
  }
}

class _PrinterConfigurationCard extends ConsumerWidget {
  const _PrinterConfigurationCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final configuration = ref.watch(printerConfigurationProvider);
    return ZxCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.printerConfiguration,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: AppSpacing.sm),
          configuration.when(
            loading: () => const ZxLoading(),
            error: (error, _) => Text('${l10n.printerConfiguration}: $error'),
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
