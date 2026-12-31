import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/undo/undo_service.dart';
import '../../../../core/utils/result.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../domain/entities/catalog_entities.dart';
import '../providers/product_providers.dart';

class LookupsPage extends ConsumerWidget {
  const LookupsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canEdit = ref
        .watch(sessionControllerProvider)
        .can(ZxPermission.createProducts.code);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Categories, brands & units',
          subtitle: 'Reference lists used when creating products.',
          action: OutlinedButton(
            onPressed: () => context.go('/products'),
            child: const Text('Back to products'),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _LookupColumn(
                  title: 'Categories',
                  keyPrefix: 'category',
                  items: ref.watch(categoriesProvider),
                  canEdit: canEdit,
                  onAdd: (name, _) =>
                      ref.read(productActionsProvider).saveCategory(name),
                  onRename: (id, name, _) => ref
                      .read(productActionsProvider)
                      .saveCategory(name, id: id),
                  onDelete: (id) =>
                      ref.read(productActionsProvider).deleteCategory(id),
                  onRestore: (id) =>
                      ref.read(productActionsProvider).restoreCategory(id),
                ),
              ),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: _LookupColumn(
                  title: 'Brands',
                  keyPrefix: 'brand',
                  items: ref.watch(brandsProvider),
                  canEdit: canEdit,
                  onAdd: (name, _) =>
                      ref.read(productActionsProvider).saveBrand(name),
                  onRename: (id, name, _) =>
                      ref.read(productActionsProvider).saveBrand(name, id: id),
                  onDelete: (id) =>
                      ref.read(productActionsProvider).deleteBrand(id),
                  onRestore: (id) =>
                      ref.read(productActionsProvider).restoreBrand(id),
                ),
              ),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: _LookupColumn(
                  title: 'Units',
                  keyPrefix: 'unit',
                  items: ref.watch(unitsProvider),
                  canEdit: canEdit,
                  hasSymbol: true,
                  onAdd: (name, symbol) => ref
                      .read(productActionsProvider)
                      .saveUnit(name, symbol ?? ''),
                  onRename: (id, name, symbol) => ref
                      .read(productActionsProvider)
                      .saveUnit(name, symbol ?? '', id: id),
                  onDelete: (id) =>
                      ref.read(productActionsProvider).deleteUnit(id),
                  onRestore: (id) =>
                      ref.read(productActionsProvider).restoreUnit(id),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

typedef _AddCallback = Future<dynamic> Function(String name, String? symbol);
typedef _RenameCallback = Future<dynamic> Function(
  String id,
  String name,
  String? symbol,
);

class _LookupColumn extends ConsumerWidget {
  const _LookupColumn({
    required this.title,
    required this.keyPrefix,
    required this.items,
    required this.canEdit,
    required this.onAdd,
    required this.onRename,
    required this.onDelete,
    required this.onRestore,
    this.hasSymbol = false,
  });

  final String title;
  final String keyPrefix;
  final AsyncValue<List<LookupItem>> items;
  final bool canEdit;
  final bool hasSymbol;
  final _AddCallback onAdd;
  final _RenameCallback onRename;
  final Future<Result<void>> Function(String id) onDelete;
  final Future<Result<void>> Function(String id) onRestore;

  Future<void> _edit(BuildContext context, {LookupItem? existing}) async {
    final name = TextEditingController(text: existing?.name ?? '');
    final symbol = TextEditingController(text: existing?.symbol ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(existing == null ? 'Add ${title.toLowerCase()}' : 'Rename'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Name'),
            ),
            if (hasSymbol) ...[
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: symbol,
                decoration:
                    const InputDecoration(labelText: 'Symbol (e.g. pcs)'),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (saved != true) return;
    final result = existing == null
        ? await onAdd(name.text, hasSymbol ? symbol.text : null)
        : await onRename(
            existing.id,
            name.text,
            hasSymbol ? symbol.text : null,
          );
    name.dispose();
    symbol.dispose();
    if (!context.mounted) return;
    // ignore: avoid_dynamic_calls
    result.fold(
      (failure) => ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(failure.message as String))),
      (_) {},
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ZxCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (canEdit)
                IconButton(
                  tooltip: 'Add',
                  onPressed: () => _edit(context),
                  icon: const Icon(Icons.add),
                ),
            ],
          ),
          const Divider(),
          Expanded(
            child: items.when(
              loading: () => const ZxLoading(),
              error: (error, _) => Text('$error'),
              data: (list) => list.isEmpty
                  ? ZxEmptyState(
                      title: 'Nothing here yet',
                      message: 'Add your first ${title.toLowerCase()}.',
                      icon: Icons.label_outline,
                    )
                  : ListView.builder(
                      itemCount: list.length,
                      itemBuilder: (context, index) {
                        final item = list[index];
                        return ListTile(
                          dense: true,
                          title: Text(item.name),
                          subtitle:
                              item.symbol == null ? null : Text(item.symbol!),
                          trailing: canEdit
                              ? Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      tooltip: 'Edit',
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                        size: 18,
                                      ),
                                      onPressed: () =>
                                          _edit(context, existing: item),
                                    ),
                                    IconButton(
                                      tooltip: 'Delete',
                                      icon: const Icon(
                                        Icons.delete_outline,
                                        size: 18,
                                      ),
                                      onPressed: () => showUndoDeleteSnackBar(
                                        context: context,
                                        ref: ref,
                                        key: '$keyPrefix:${item.id}',
                                        message: 'Deleted ${item.name}',
                                        commit: () => onDelete(item.id),
                                        restore: () => onRestore(item.id),
                                      ),
                                    ),
                                  ],
                                )
                              : null,
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
