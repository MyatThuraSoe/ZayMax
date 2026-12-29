import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/entities/expense_entities.dart';
import '../providers/expense_providers.dart';

class ExpensesPage extends ConsumerWidget {
  const ExpensesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final rows = ref.watch(expensesProvider);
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
    if (confirmed != true || !context.mounted) return;
    final amountMinor = int.tryParse(amount.text.trim()) ?? 0;
    final result = await ref.read(expenseActionsProvider).record(
          ExpenseDraft(
            categoryId: categoryId,
            description: description.text,
            amountMinor: amountMinor,
            incurredAt: DateTime.now(),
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
