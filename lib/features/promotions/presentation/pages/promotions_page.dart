import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../products/domain/entities/catalog_entities.dart';
import '../../../products/presentation/providers/product_providers.dart';
import '../../domain/entities/promotion_entities.dart';
import '../providers/promotion_providers.dart';

class PromotionsPage extends ConsumerWidget {
  const PromotionsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionControllerProvider);
    final canManage = session.can(ZxPermission.managePromotions.code);
    final promotions = ref.watch(promotionsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Promotions',
          subtitle:
              'Active, in-date promotions apply the single best tier per cart line.',
          action: canManage
              ? FilledButton.icon(
                  onPressed: () => _openEditor(context, ref, null),
                  icon: const Icon(Icons.add),
                  label: const Text('New promotion'),
                )
              : null,
        ),
        const SizedBox(height: AppSpacing.lg),
        Expanded(
          child: promotions.when(
            loading: () => const ZxLoading(),
            error: (error, _) => ZxEmptyState(
              title: 'Could not load promotions',
              message: '$error',
              icon: Icons.error_outline,
            ),
            data: (rows) => rows.isEmpty
                ? ZxEmptyState(
                    title: 'No promotions yet',
                    message:
                        'Create a promotion with quantity tiers to reward bulk purchases.',
                    icon: Icons.local_offer_outlined,
                    action: canManage
                        ? FilledButton(
                            onPressed: () => _openEditor(context, ref, null),
                            child: const Text('New promotion'),
                          )
                        : null,
                  )
                : ZxCard(
                    padding: EdgeInsets.zero,
                    child: SingleChildScrollView(
                      child: SizedBox(
                        width: double.infinity,
                        child: DataTable(
                          columns: const [
                            DataColumn(label: Text('Promotion')),
                            DataColumn(label: Text('Type')),
                            DataColumn(label: Text('Scope')),
                            DataColumn(label: Text('Dates')),
                            DataColumn(label: Text('Priority')),
                            DataColumn(label: Text('Status')),
                            DataColumn(label: Text('')),
                          ],
                          rows: [
                            for (final promotion in rows)
                              DataRow(
                                cells: [
                                  DataCell(
                                    Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          promotion.name,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        Text(
                                          promotion.tiers
                                              .map(
                                                (tier) => '≥${tier.minQty} → '
                                                    '${promotion.type == PromotionType.percentageOff ? '${tier.value / 100}%' : _money(tier.value)}',
                                              )
                                              .join('  •  '),
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                  DataCell(Text(promotion.type.label)),
                                  DataCell(
                                    Text(
                                      promotion.scope ==
                                                  PromotionScope.product ||
                                              promotion.scope ==
                                                  PromotionScope.category
                                          ? '${promotion.scope.label}: '
                                              '${promotion.scopeName ?? '-'}'
                                          : promotion.scope.label,
                                    ),
                                  ),
                                  DataCell(
                                    Text(
                                      '${_date(promotion.startsAt)} → '
                                      '${_date(promotion.endsAt)}',
                                    ),
                                  ),
                                  DataCell(Text('${promotion.priority}')),
                                  DataCell(
                                    Chip(
                                      label: Text(
                                        promotion.isActive
                                            ? 'Active'
                                            : 'Inactive',
                                      ),
                                      backgroundColor: promotion.isActive
                                          ? Colors.green.shade100
                                          : null,
                                      visualDensity: VisualDensity.compact,
                                    ),
                                  ),
                                  DataCell(
                                    canManage
                                        ? Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              IconButton(
                                                tooltip: 'Edit',
                                                onPressed: () => _openEditor(
                                                  context,
                                                  ref,
                                                  promotion,
                                                ),
                                                icon: const Icon(
                                                  Icons.edit_outlined,
                                                  size: 19,
                                                ),
                                              ),
                                              IconButton(
                                                tooltip: promotion.isActive
                                                    ? 'Deactivate'
                                                    : 'Activate',
                                                onPressed: () async {
                                                  final result = await ref
                                                      .read(
                                                        promotionActionsProvider,
                                                      )
                                                      .setActive(
                                                        promotion.id,
                                                        !promotion.isActive,
                                                      );
                                                  if (!context.mounted) return;
                                                  result.fold(
                                                    (failure) => _snack(
                                                      context,
                                                      failure.message,
                                                    ),
                                                    (_) {},
                                                  );
                                                },
                                                icon: Icon(
                                                  promotion.isActive
                                                      ? Icons.toggle_on_outlined
                                                      : Icons
                                                          .toggle_off_outlined,
                                                  size: 21,
                                                ),
                                              ),
                                              IconButton(
                                                tooltip: 'Delete',
                                                onPressed: () async {
                                                  final result = await ref
                                                      .read(
                                                        promotionActionsProvider,
                                                      )
                                                      .delete(promotion.id);
                                                  if (!context.mounted) return;
                                                  result.fold(
                                                    (failure) => _snack(
                                                      context,
                                                      failure.message,
                                                    ),
                                                    (_) => ScaffoldMessenger.of(
                                                      context,
                                                    ).showSnackBar(
                                                      SnackBar(
                                                        content: Text(
                                                          '${promotion.name} deleted.',
                                                        ),
                                                        duration:
                                                            const Duration(
                                                          seconds: 5,
                                                        ),
                                                        action: SnackBarAction(
                                                          label: 'Undo',
                                                          onPressed: () => ref
                                                              .read(
                                                                promotionActionsProvider,
                                                              )
                                                              .restore(
                                                                promotion.id,
                                                              ),
                                                        ),
                                                      ),
                                                    ),
                                                  );
                                                },
                                                icon: const Icon(
                                                  Icons.delete_outline,
                                                  size: 19,
                                                ),
                                              ),
                                            ],
                                          )
                                        : const SizedBox.shrink(),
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
}

void _snack(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message)),
  );
}

String _money(int minor) {
  final major = minor ~/ 100;
  final cents = (minor % 100).abs().toString().padLeft(2, '0');
  return '$major.$cents';
}

String _date(DateTime value) =>
    '${value.year}-${value.month.toString().padLeft(2, '0')}-'
    '${value.day.toString().padLeft(2, '0')}';

Future<void> _openEditor(
  BuildContext context,
  WidgetRef ref,
  Promotion? existing,
) async {
  final saved = await showDialog<bool>(
    context: context,
    builder: (_) => _PromotionEditorDialog(existing: existing),
  );
  if (saved == true && context.mounted) {
    _snack(
      context,
      existing == null ? 'Promotion created.' : 'Promotion updated.',
    );
  }
}

class _TierForm {
  _TierForm({String minQty = '1', String value = ''})
      : minQty = TextEditingController(text: minQty),
        value = TextEditingController(text: value);
  final TextEditingController minQty;
  final TextEditingController value;
  void dispose() {
    minQty.dispose();
    value.dispose();
  }
}

class _PromotionEditorDialog extends ConsumerStatefulWidget {
  const _PromotionEditorDialog({this.existing});
  final Promotion? existing;

  @override
  ConsumerState<_PromotionEditorDialog> createState() =>
      _PromotionEditorDialogState();
}

class _PromotionEditorDialogState
    extends ConsumerState<_PromotionEditorDialog> {
  late final TextEditingController _name;
  late final TextEditingController _priority;
  late PromotionType _type;
  late PromotionScope _scope;
  String? _scopeId;
  late DateTime _startsAt;
  late DateTime _endsAt;
  late bool _isActive;
  final List<_TierForm> _tiers = [];
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    final now = DateTime.now();
    _name = TextEditingController(text: existing?.name ?? '');
    _priority = TextEditingController(text: '${existing?.priority ?? 0}');
    _type = existing?.type ?? PromotionType.percentageOff;
    _scope = existing?.scope ?? PromotionScope.all;
    _scopeId = existing?.scopeId;
    _startsAt = existing?.startsAt ?? DateTime(now.year, now.month, now.day);
    _endsAt = existing?.endsAt ??
        DateTime(now.year, now.month, now.day).add(const Duration(days: 30));
    _isActive = existing?.isActive ?? true;
    final tiers = existing?.tiers ?? const <PromotionTier>[];
    if (tiers.isEmpty) {
      _tiers.add(_TierForm());
    } else {
      for (final tier in tiers) {
        _tiers.add(
          _TierForm(minQty: '${tier.minQty}', value: '${tier.value}'),
        );
      }
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _priority.dispose();
    for (final tier in _tiers) {
      tier.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final products = ref.watch(productListProvider).value ?? const [];
    final categories = ref.watch(categoriesProvider).value ?? const [];
    final scopeOptions = _scope == PromotionScope.product
        ? [
            for (final ProductDetail product in products)
              (id: product.id, label: product.name),
          ]
        : _scope == PromotionScope.category
            ? [
                for (final LookupItem category in categories)
                  (id: category.id, label: category.name),
              ]
            : const <({String id, String label})>[];
    final validScopeId =
        scopeOptions.any((option) => option.id == _scopeId) ? _scopeId : null;

    return AlertDialog(
      title: Text(widget.existing == null ? 'New promotion' : 'Edit promotion'),
      content: SizedBox(
        width: 620,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Name'),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<PromotionType>(
                      initialValue: _type,
                      decoration:
                          const InputDecoration(labelText: 'Discount type'),
                      items: [
                        for (final type in PromotionType.values)
                          DropdownMenuItem(
                            value: type,
                            child: Text(type.label),
                          ),
                      ],
                      onChanged: (value) {
                        if (value != null) setState(() => _type = value);
                      },
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: DropdownButtonFormField<PromotionScope>(
                      initialValue: _scope,
                      decoration: const InputDecoration(labelText: 'Scope'),
                      items: [
                        for (final scope in PromotionScope.values)
                          DropdownMenuItem(
                            value: scope,
                            child: Text(scope.label),
                          ),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setState(() {
                            _scope = value;
                            _scopeId = null;
                          });
                        }
                      },
                    ),
                  ),
                ],
              ),
              if (scopeOptions.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                DropdownButtonFormField<String>(
                  initialValue: validScopeId,
                  decoration: InputDecoration(
                    labelText: _scope == PromotionScope.product
                        ? 'Product'
                        : 'Category',
                  ),
                  items: [
                    for (final option in scopeOptions)
                      DropdownMenuItem(
                        value: option.id,
                        child: Text(option.label),
                      ),
                  ],
                  onChanged: (value) => setState(() => _scopeId = value),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickDate(start: true),
                      icon: const Icon(Icons.event_outlined),
                      label: Text('Starts ${_date(_startsAt)}'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickDate(start: false),
                      icon: const Icon(Icons.event_available_outlined),
                      label: Text('Ends ${_date(_endsAt)}'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _priority,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Priority (higher wins ties)',
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Active'),
                    value: _isActive,
                    onChanged: (value) => setState(() => _isActive = value),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Tiers',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => setState(() => _tiers.add(_TierForm())),
                    icon: const Icon(Icons.add),
                    label: const Text('Add tier'),
                  ),
                ],
              ),
              Text(
                _type == PromotionType.percentageOff
                    ? 'Value is basis points (1000 = 10%).'
                    : 'Value is minor units off per unit.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.sm),
              for (var index = 0; index < _tiers.length; index++)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _tiers[index].minQty,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Min qty',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: TextField(
                          controller: _tiers[index].value,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Value',
                            isDense: true,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Remove tier',
                        onPressed: _tiers.length <= 1
                            ? null
                            : () => setState(() {
                                  _tiers.removeAt(index).dispose();
                                }),
                        icon: const Icon(Icons.remove_circle_outline),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving…' : 'Save promotion'),
        ),
      ],
    );
  }

  Future<void> _pickDate({required bool start}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: start ? _startsAt : _endsAt,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      if (start) {
        _startsAt = DateTime(picked.year, picked.month, picked.day);
      } else {
        _endsAt = DateTime(picked.year, picked.month, picked.day, 23, 59, 59);
      }
    });
  }

  Future<void> _save() async {
    final tiers = <PromotionTier>[];
    for (final tier in _tiers) {
      final minQty = int.tryParse(tier.minQty.text.trim());
      final value = int.tryParse(tier.value.text.trim());
      if (minQty == null || value == null) {
        _snack(
          context,
          'Tier minimum quantity and value must be whole numbers.',
        );
        return;
      }
      tiers.add(PromotionTier(minQty: minQty, value: value));
    }
    setState(() => _saving = true);
    final result = await ref.read(promotionActionsProvider).save(
          PromotionDraft(
            id: widget.existing?.id,
            name: _name.text,
            type: _type,
            scope: _scope,
            scopeId: _scope == PromotionScope.all ? null : _scopeId,
            startsAt: _startsAt,
            endsAt: _endsAt,
            isActive: _isActive,
            priority: int.tryParse(_priority.text.trim()) ?? 0,
            tiers: tiers,
          ),
        );
    if (!mounted) return;
    setState(() => _saving = false);
    result.fold(
      (failure) => _snack(context, failure.message),
      (_) => Navigator.pop(context, true),
    );
  }
}
