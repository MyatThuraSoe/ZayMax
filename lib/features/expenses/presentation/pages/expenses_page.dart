import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../domain/entities/expense_entities.dart';
import '../providers/expense_providers.dart';

class ExpensesPage extends ConsumerWidget {
  const ExpensesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = ref.watch(expensesProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Expenses',
          subtitle: 'Branch expenses and cash outflows.',
          action: FilledButton.icon(
            onPressed: () => _showExpenseDialog(context, ref),
            icon: const Icon(Icons.add),
            label: const Text('Record expense'),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Expanded(
          child: rows.when(
            loading: () => const ZxLoading(),
            error: (error, _) => ZxEmptyState(
              title: 'Could not load expenses',
              message: '$error',
              icon: Icons.error_outline,
            ),
            data: (items) => items.isEmpty
                ? const ZxEmptyState(
                    title: 'No expenses yet',
                    message:
                        'Record rent, utilities and other operating costs.',
                    icon: Icons.payments_outlined,
                  )
                : ZxCard(
                    padding: EdgeInsets.zero,
                    child: SingleChildScrollView(
                      child: SizedBox(
                        width: double.infinity,
                        child: DataTable(
                          columns: const [
                            DataColumn(label: Text('Date')),
                            DataColumn(label: Text('Category')),
                            DataColumn(label: Text('Description')),
                            DataColumn(label: Text('Method')),
                            DataColumn(label: Text('Amount'), numeric: true),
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
          title: const Text('Record expense'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: categoryId,
                  decoration: const InputDecoration(labelText: 'Category'),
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
                ZxTextField(controller: description, label: 'Description'),
                const SizedBox(height: 12),
                ZxTextField(
                  controller: amount,
                  label: 'Amount (Ks)',
                  keyboardType: TextInputType.number,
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
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Save'),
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
          .showSnackBar(const SnackBar(content: Text('Expense recorded.'))),
    );
  }

  Future<bool> _showCategoryDialog(BuildContext context, WidgetRef ref) async {
    final name = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Create expense category'),
        content: ZxTextField(controller: name, label: 'Category name'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Create'),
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
