import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as path;
import 'package:uuid/uuid.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/undo/undo_service.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../domain/entities/expense_entities.dart';
import '../providers/expense_providers.dart';

class ExpensesPage extends ConsumerWidget {
  const ExpensesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final rows = ref.watch(expensesProvider);
    final canManage = ref
        .watch(sessionControllerProvider)
        .can(ZxPermission.manageExpenses.code);
    final items = rows.value ?? const <ExpenseSummary>[];
    final showAttachmentColumn =
        canManage || items.any((item) => item.attachmentPath != null);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: l10n.navExpenses,
          subtitle: l10n.expensesSubtitle,
          action: FilledButton.icon(
            onPressed: () => _showExpenseDialog(context, ref),
            icon: const Icon(Icons.add),
            label: Text(l10n.recordExpense),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Expanded(
          child: rows.when(
            loading: () => const ZxLoading(),
            error: (error, _) => ZxEmptyState(
              title: l10n.expensesLoadError,
              message: '$error',
              icon: Icons.error_outline,
            ),
            data: (items) => items.isEmpty
                ? ZxEmptyState(
                    title: l10n.noExpensesYet,
                    message: l10n.expensesEmptyHint,
                    icon: Icons.payments_outlined,
                  )
                : ZxCard(
                    padding: EdgeInsets.zero,
                    child: SingleChildScrollView(
                      child: SizedBox(
                        width: double.infinity,
                        child: DataTable(
                          columns: [
                            DataColumn(label: Text(l10n.date)),
                            DataColumn(label: Text(l10n.category)),
                            DataColumn(label: Text(l10n.description)),
                            DataColumn(label: Text(l10n.method)),
                            DataColumn(label: Text(l10n.amount), numeric: true),
                            if (showAttachmentColumn)
                              DataColumn(label: Text(l10n.attachment)),
                            if (canManage)
                              const DataColumn(label: SizedBox.shrink()),
                          ],
                          rows: [
                            for (final item in items)
                              DataRow(
                                cells: [
                                  DataCell(Text(_date(item.incurredAt))),
                                  DataCell(Text(item.categoryName)),
                                  DataCell(Text(item.description)),
                                  DataCell(Text(item.paymentMethod)),
                                  DataCell(
                                    Text(Money(item.amountMinor).format()),
                                  ),
                                  if (showAttachmentColumn)
                                    DataCell(
                                      item.attachmentPath == null
                                          ? const SizedBox.shrink()
                                          : InkWell(
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                              onTap: () => _showAttachment(
                                                context,
                                                ref,
                                                item,
                                                canManage,
                                              ),
                                              child: Tooltip(
                                                message: l10n.viewAttachment,
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    _attachmentIcon(item, context),
                                                    const SizedBox(width: 4),
                                                    Text(
                                                      path.basename(item.attachmentPath!),
                                                      style: Theme.of(context)
                                                          .textTheme
                                                          .bodySmall,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                    ),
                                  if (canManage)
                                    DataCell(
                                      IconButton(
                                        tooltip: l10n.delete,
                                        icon: const Icon(Icons.delete_outline),
                                        onPressed: () => showUndoDeleteSnackBar(
                                          context: context,
                                          ref: ref,
                                          key: 'expense:${item.id}',
                                          message: l10n.deletedItem(
                                            item.description,
                                          ),
                                          commit: () => ref
                                              .read(expenseActionsProvider)
                                              .deleteExpense(item.id),
                                          restore: () => ref
                                              .read(expenseActionsProvider)
                                              .restoreExpense(item.id),
                                        ),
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
        ),
      ],
    );
  }

  static String _date(DateTime value) =>
      '${value.year}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

  static Widget _attachmentIcon(ExpenseSummary item, BuildContext context) {
    final ext = path.extension(item.attachmentPath ?? '');
    return Icon(
      ext.toLowerCase() == '.pdf'
          ? Icons.picture_as_pdf_outlined
          : Icons.insert_drive_file,
      size: 16,
      color: Theme.of(context).colorScheme.primary,
    );
  }

  Future<void> _showAttachment(
    BuildContext context,
    WidgetRef ref,
    ExpenseSummary item,
    bool canManage,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final store = ref.read(expenseAttachmentStoreProvider);
    final attachmentPath = item.attachmentPath;
    if (attachmentPath == null) return;
    final file = File(attachmentPath);
    if (!await file.exists()) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.attachmentMissing)),
      );
      return;
    }
    final isImage = store.isImage(attachmentPath);
    showDialog<void>(
      // ignore: use_build_context_synchronously
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.attachment),
        content: SizedBox(
          width: 520,
          child: isImage
              ? InteractiveViewer(
                  child: Image.file(file, fit: BoxFit.contain),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.picture_as_pdf_outlined, size: 40),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(child: Text(path.basename(attachmentPath))),
                  ],
                ),
        ),
        actions: [
          if (!isImage)
            TextButton.icon(
              onPressed: () async {
                final opened = await store.openExternally(attachmentPath);
                if (!opened && dialogContext.mounted) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    SnackBar(content: Text(l10n.attachmentOpenError)),
                  );
                }
              },
              icon: const Icon(Icons.open_in_new),
              label: Text(l10n.openAttachment),
            ),
          if (canManage)
            TextButton(
              onPressed: () async {
                Navigator.of(dialogContext).pop();
                final result = await ref
                    .read(expenseActionsProvider)
                    .setExpenseAttachment(item.id, null);
                if (!context.mounted) return;
                result.fold(
                  (failure) => ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(failure.message)),
                  ),
                  (_) => ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(l10n.attachmentRemoved)),
                  ),
                );
              },
              child: Text(l10n.removeAttachment),
            ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(l10n.close),
          ),
        ],
      ),
    );
  }

  Future<void> _showExpenseDialog(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context)!;
    final categories = await ref.read(expenseCategoriesProvider.future);
    if (!context.mounted) return;
    if (categories.isEmpty) {
      final created = await _showCategoryDialog(context, ref);
      if (!created || !context.mounted) return;
    }
    final fresh = await ref.refresh(expenseCategoriesProvider.future);
    if (!context.mounted || fresh.isEmpty) return;
    final description = TextEditingController();
    final amount = TextEditingController();
    var categoryId = fresh.first.id;
    String? attachmentPath;
    final wasMounted = context.mounted;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(l10n.recordExpense),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: categoryId,
                  decoration: InputDecoration(labelText: l10n.category),
                  items: [
                    for (final category in fresh.where((c) => c.isActive))
                      DropdownMenuItem(
                        value: category.id,
                        child: Text(category.name),
                      ),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => categoryId = value);
                  },
                ),
                const SizedBox(height: 12),
                ZxTextField(controller: description, label: l10n.description),
                const SizedBox(height: 12),
                ZxTextField(
                  controller: amount,
                  label: '${l10n.amount} (Ks)',
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        attachmentPath == null
                            ? l10n.noAttachmentSelected
                            : path.basename(attachmentPath!),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (attachmentPath != null)
                      IconButton(
                        tooltip: l10n.removeAttachment,
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(() => attachmentPath = null),
                      ),
                    TextButton.icon(
                      onPressed: () async {
                        try {
                          final picked = await ref
                              .read(expenseAttachmentStoreProvider)
                              .pickAndCopy();
                          if (picked != null) {
                            setState(() => attachmentPath = picked);
                          }
                        } catch (_) {
                          if (!dialogContext.mounted) return;
                          ScaffoldMessenger.of(dialogContext).showSnackBar(
                            SnackBar(
                              content: Text(l10n.attachmentPickFailed),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.attach_file),
                      label: Text(
                        attachmentPath == null
                            ? l10n.attachReceipt
                            : l10n.changeAttachment,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(l10n.save),
            ),
          ],
        ),
      ),
    );
    if (!wasMounted || confirmed != true) return;
    final amountMinor = int.tryParse(amount.text.trim()) ?? 0;
    final result = await ref.read(expenseActionsProvider).record(
          ExpenseDraft(
            categoryId: categoryId,
            description: description.text,
            amountMinor: amountMinor,
            incurredAt: DateTime.now(),
            attachmentPath: attachmentPath,
            idempotencyKey: const Uuid().v4(),
          ),
        );
    if (!context.mounted) return;
    result.fold(
      (failure) => ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(failure.message))),
      (_) => ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.expenseRecorded))),
    );
  }

  Future<bool> _showCategoryDialog(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context)!;
    final name = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.createExpenseCategory),
        content: ZxTextField(controller: name, label: l10n.categoryName),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.create),
          ),
        ],
      ),
    );
    if (confirmed != true) return false;
    final result = await ref
        .read(expenseActionsProvider)
        .createCategory(ExpenseCategoryDraft(name: name.text));
    return result.fold((_) => false, (_) => true);
  }
}
