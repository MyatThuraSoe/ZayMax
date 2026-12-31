import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../printing/domain/entities/printing_entities.dart';
import '../../../printing/presentation/providers/printing_actions.dart';
import '../../domain/entities/catalog_entities.dart';
import '../providers/product_providers.dart';

class ProductEditorPage extends ConsumerStatefulWidget {
  const ProductEditorPage({this.productId, super.key});
  final String? productId;

  @override
  ConsumerState<ProductEditorPage> createState() => _ProductEditorPageState();
}

class _VariantForm {
  _VariantForm({
    this.id,
    String name = '',
    String sku = '',
    String cost = '0',
    String price = '0',
    String wholesale = '',
    String barcode = '',
    String lowStock = '5',
    this.hasExpiry = false,
    this.expiryDate,
  })  : name = TextEditingController(text: name),
        sku = TextEditingController(text: sku),
        cost = TextEditingController(text: cost),
        price = TextEditingController(text: price),
        wholesale = TextEditingController(text: wholesale),
        barcode = TextEditingController(text: barcode),
        lowStock = TextEditingController(text: lowStock);

  final String? id;
  final TextEditingController name;
  final TextEditingController sku;
  final TextEditingController cost;
  final TextEditingController price;
  final TextEditingController wholesale;
  final TextEditingController barcode;
  final TextEditingController lowStock;
  bool hasExpiry;
  DateTime? expiryDate;

  void dispose() {
    for (final controller in [
      name,
      sku,
      cost,
      price,
      wholesale,
      barcode,
      lowStock,
    ]) {
      controller.dispose();
    }
  }

  VariantDraft toDraft() => VariantDraft(
        id: id,
        name: name.text.trim().isEmpty ? null : name.text.trim(),
        sku: sku.text,
        costPriceMinor: int.tryParse(cost.text.replaceAll(',', '')) ?? 0,
        sellingPriceMinor: int.tryParse(price.text.replaceAll(',', '')) ?? 0,
        wholesalePriceMinor: int.tryParse(wholesale.text.replaceAll(',', '')),
        barcode: barcode.text.trim().isEmpty ? null : barcode.text.trim(),
        lowStockThreshold: int.tryParse(lowStock.text) ?? 5,
        hasExpiry: hasExpiry,
        expiryDate: hasExpiry ? expiryDate : null,
      );
}

class _ProductEditorPageState extends ConsumerState<ProductEditorPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _description = TextEditingController();
  String? _categoryId;
  String? _brandId;
  String? _unitId;
  bool _hasVariants = false;
  bool _isActive = true;
  bool _loading = true;
  bool _saving = false;
  List<_VariantForm> _variants = [_VariantForm()];

  bool get _isEditing => widget.productId != null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!_isEditing) {
      setState(() => _loading = false);
      return;
    }
    final organizationId = ref.read(activeOrganizationIdProvider);
    final product = organizationId == null
        ? null
        : await ref
            .read(productRepositoryProvider)
            .productById(organizationId, widget.productId!);
    if (!mounted) return;
    if (product == null) {
      setState(() => _loading = false);
      return;
    }
    _name.text = product.name;
    _description.text = product.description ?? '';
    _categoryId = product.categoryId;
    _brandId = product.brandId;
    _unitId = product.unitId;
    _hasVariants = product.hasVariants;
    _isActive = product.isActive;
    for (final variant in _variants) {
      variant.dispose();
    }
    _variants = product.variants
        .map(
          (variant) => _VariantForm(
            id: variant.id,
            name: variant.name ?? '',
            sku: variant.sku,
            cost: '${variant.costPriceMinor}',
            price: '${variant.sellingPriceMinor}',
            wholesale: variant.wholesalePriceMinor?.toString() ?? '',
            barcode: variant.barcode ?? '',
            lowStock: '${variant.lowStockThreshold}',
            hasExpiry: variant.hasExpiry,
            expiryDate: variant.expiryDate,
          ),
        )
        .toList();
    if (_variants.isEmpty) _variants = [_VariantForm()];
    setState(() => _loading = false);
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    for (final variant in _variants) {
      variant.dispose();
    }
    super.dispose();
  }

  Future<void> _fillSku(_VariantForm variant) async {
    if (variant.sku.text.trim().isNotEmpty) return;
    final sku = await ref.read(productActionsProvider).suggestSku(_name.text);
    if (!mounted) return;
    final suffix = _variants.indexOf(variant);
    variant.sku.text = _hasVariants && suffix > 0 ? '$sku-${suffix + 1}' : sku;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_unitId == null) {
      _notify('Select a unit of measure.');
      return;
    }

    setState(() => _saving = true);
    final draft = ProductDraft(
      id: widget.productId,
      name: _name.text,
      description: _description.text,
      categoryId: _categoryId,
      brandId: _brandId,
      unitId: _unitId!,
      hasVariants: _hasVariants,
      isActive: _isActive,
      variants: _variants.map((variant) => variant.toDraft()).toList(),
    );
    final result = await ref.read(productActionsProvider).saveProduct(draft);
    if (!mounted) return;
    setState(() => _saving = false);
    result.fold(
      (failure) => _notify(failure.message),
      (_) {
        _notify(_isEditing ? 'Product updated.' : 'Product created.');
        context.go('/products');
      },
    );
  }

  void _generateBarcode(_VariantForm variant) {
    final seed = variant.sku.text.trim();
    if (seed.isEmpty) {
      _notify('Enter a SKU before generating a barcode.');
      return;
    }
    variant.barcode.text =
        ref.read(printingActionsProvider).generateBarcode(seed);
  }

  Future<void> _printLabel(_VariantForm variant) async {
    if (!_formKey.currentState!.validate()) return;
    final code = variant.barcode.text.trim().isEmpty
        ? variant.sku.text.trim()
        : variant.barcode.text.trim();
    if (code.isEmpty) {
      _notify('Enter a SKU or barcode before printing a label.');
      return;
    }
    final price = int.tryParse(variant.price.text.replaceAll(',', '')) ?? 0;
    try {
      final printed = await ref.read(printingActionsProvider).printLabel(
            LabelData(
              productName: _name.text.trim(),
              variantName: variant.name.text.trim(),
              sku: variant.sku.text.trim(),
              barcode: code,
              sellingPriceMinor: price,
            ),
          );
      if (!mounted) return;
      _notify(printed ? 'Label sent to printer.' : 'Printing cancelled.');
    } catch (error) {
      if (!mounted) return;
      _notify('Could not print label: $error');
    }
  }

  Future<void> _archive() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Archive product?'),
        content: const Text(
          'The product will be hidden from the catalog. Sales history is kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Archive'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final result = await ref
        .read(productActionsProvider)
        .archiveProduct(widget.productId!);
    if (!mounted) return;
    result.fold(
      (failure) => _notify(failure.message),
      (_) => context.go('/products'),
    );
  }

  void _notify(String message) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(message)));

  @override
  Widget build(BuildContext context) {
    if (_loading) return const ZxLoading();
    final session = ref.watch(sessionControllerProvider);
    final categories = ref.watch(categoriesProvider).value ?? const [];
    final brands = ref.watch(brandsProvider).value ?? const [];
    final units = ref.watch(unitsProvider).value ?? const [];
    final canSeeCost = session.can(ZxPermission.viewCostPrices.code);
    final canDelete = session.can(ZxPermission.deleteProducts.code);

    return Form(
      key: _formKey,
      child: ListView(
        children: [
          PageHeader(
            title: _isEditing ? 'Edit product' : 'New product',
            subtitle:
                'Simple products have one variant. Enable variants for sizes, colours or packs.',
            action: Wrap(
              spacing: AppSpacing.sm,
              children: [
                OutlinedButton(
                  onPressed: () => context.go('/products'),
                  child: const Text('Cancel'),
                ),
                if (_isEditing && canDelete)
                  OutlinedButton.icon(
                    onPressed: _archive,
                    icon: const Icon(Icons.archive_outlined),
                    label: const Text('Archive'),
                  ),
                FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: const Icon(Icons.save_outlined),
                  label: Text(_saving ? 'Saving...' : 'Save product'),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          ZxCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Details', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: AppSpacing.lg),
                TextFormField(
                  controller: _name,
                  decoration: const InputDecoration(labelText: 'Product name'),
                  validator: (value) =>
                      value == null || value.trim().isEmpty ? 'Required' : null,
                ),
                const SizedBox(height: AppSpacing.lg),
                TextFormField(
                  controller: _description,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Description (optional)',
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String?>(
                        initialValue: _categoryId,
                        decoration:
                            const InputDecoration(labelText: 'Category'),
                        items: [
                          const DropdownMenuItem(
                            value: null,
                            child: Text('None'),
                          ),
                          for (final item in categories)
                            DropdownMenuItem(
                              value: item.id,
                              child: Text(item.name),
                            ),
                        ],
                        onChanged: (value) =>
                            setState(() => _categoryId = value),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: DropdownButtonFormField<String?>(
                        initialValue: _brandId,
                        decoration: const InputDecoration(labelText: 'Brand'),
                        items: [
                          const DropdownMenuItem(
                            value: null,
                            child: Text('None'),
                          ),
                          for (final item in brands)
                            DropdownMenuItem(
                              value: item.id,
                              child: Text(item.name),
                            ),
                        ],
                        onChanged: (value) => setState(() => _brandId = value),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: DropdownButtonFormField<String?>(
                        initialValue: units.any((unit) => unit.id == _unitId)
                            ? _unitId
                            : null,
                        decoration: const InputDecoration(labelText: 'Unit'),
                        items: [
                          for (final item in units)
                            DropdownMenuItem(
                              value: item.id,
                              child: Text('${item.name} (${item.symbol})'),
                            ),
                        ],
                        onChanged: (value) => setState(() => _unitId = value),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.xl,
                  children: [
                    _Switch(
                      label: 'Has variants',
                      value: _hasVariants,
                      onChanged: (value) => setState(() {
                        _hasVariants = value;
                        if (!value && _variants.length > 1) {
                          for (final extra in _variants.skip(1)) {
                            extra.dispose();
                          }

                          _variants = [_variants.first];
                        }
                      }),
                    ),
                    _Switch(
                      label: 'Active',
                      value: _isActive,
                      onChanged: (value) => setState(() => _isActive = value),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          if (_variants.any((variant) => variant.id != null))
            ZxCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Price change history',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  for (final variant in _variants)
                    if (variant.id != null)
                      _PriceHistory(
                        variantId: variant.id!,
                        label: variant.sku.text.trim(),
                      ),
                ],
              ),
            ),
          if (_variants.any((variant) => variant.id != null))
            const SizedBox(height: AppSpacing.lg),
          ZxCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _hasVariants ? 'Variants' : 'Pricing & identifiers',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    if (_hasVariants)
                      OutlinedButton.icon(
                        onPressed: () =>
                            setState(() => _variants.add(_VariantForm())),
                        icon: const Icon(Icons.add),
                        label: const Text('Add variant'),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                for (var index = 0; index < _variants.length; index++) ...[
                  _VariantFields(
                    form: _variants[index],
                    showName: _hasVariants,
                    showCost: canSeeCost,
                    canRemove: _hasVariants && _variants.length > 1,
                    onGenerateSku: () => _fillSku(_variants[index]),
                    onGenerateBarcode: () => _generateBarcode(_variants[index]),
                    onPrintLabel: () => _printLabel(_variants[index]),
                    onRemove: () => setState(() {
                      _variants[index].dispose();
                      _variants.removeAt(index);
                    }),
                    onExpiryChanged: (enabled) => setState(() {
                      _variants[index].hasExpiry = enabled;
                      if (!enabled) _variants[index].expiryDate = null;
                    }),
                    onPickExpiry: () async {
                      final now = DateTime.now();
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _variants[index].expiryDate ?? now,
                        firstDate: DateTime(now.year - 5),
                        lastDate: DateTime(now.year + 20),
                      );
                      if (picked != null) {
                        setState(() {
                          _variants[index].hasExpiry = true;
                          _variants[index].expiryDate = picked;
                        });
                      }
                    },
                  ),
                  if (index < _variants.length - 1)
                    const Divider(height: AppSpacing.xxl),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PriceHistory extends ConsumerWidget {
  const _PriceHistory({required this.variantId, required this.label});

  final String variantId;
  final String label;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(priceHistoryProvider(variantId));
    return history.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(AppSpacing.sm),
        child: ZxLoading(),
      ),
      error: (error, _) => Text('Could not load $label history: $error'),
      data: (rows) => rows.isEmpty
          ? Text('$label: no price changes.')
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                for (final row in rows)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.sm),
                    child: Text(
                      '${_date(row.changedAt)} · ${row.changedByName}: '
                      'cost ${Money(row.oldCostMinor).format()} → '
                      '${Money(row.newCostMinor).format()}, '
                      'selling '
                      '${Money(row.oldSellingPriceMinor).format()} → '
                      '${Money(row.newSellingPriceMinor).format()}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
              ],
            ),
    );
  }

  static String _date(DateTime value) =>
      '${value.year}-${value.month.toString().padLeft(2, '0')}'
      '-${value.day.toString().padLeft(2, '0')} '
      '${value.hour.toString().padLeft(2, '0')}'
      ':${value.minute.toString().padLeft(2, '0')}';
}

class _Switch extends StatelessWidget {
  const _Switch({
    required this.label,
    required this.value,
    required this.onChanged,
  });
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Switch(value: value, onChanged: onChanged),
          const SizedBox(width: AppSpacing.sm),
          Text(label),
        ],
      );
}

class _VariantFields extends StatelessWidget {
  const _VariantFields({
    required this.form,
    required this.showName,
    required this.showCost,
    required this.canRemove,
    required this.onGenerateSku,
    required this.onGenerateBarcode,
    required this.onPrintLabel,
    required this.onRemove,
    required this.onExpiryChanged,
    required this.onPickExpiry,
  });

  final _VariantForm form;
  final bool showName;
  final bool showCost;
  final bool canRemove;
  final VoidCallback onGenerateSku;
  final VoidCallback onGenerateBarcode;
  final VoidCallback onPrintLabel;
  final VoidCallback onRemove;
  final ValueChanged<bool> onExpiryChanged;
  final VoidCallback onPickExpiry;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            if (showName) ...[
              Expanded(
                child: TextFormField(
                  controller: form.name,
                  decoration: const InputDecoration(
                    labelText: 'Variant name (e.g. Black / M)',
                  ),
                  validator: (value) =>
                      value == null || value.trim().isEmpty ? 'Required' : null,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
            ],
            Expanded(
              child: TextFormField(
                controller: form.sku,
                decoration: InputDecoration(
                  labelText: 'SKU',
                  suffixIcon: IconButton(
                    tooltip: 'Generate SKU',
                    icon: const Icon(Icons.auto_awesome),
                    onPressed: onGenerateSku,
                  ),
                ),
                validator: (value) =>
                    value == null || value.trim().isEmpty ? 'Required' : null,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: TextFormField(
                controller: form.barcode,
                decoration: InputDecoration(
                  labelText: 'Barcode (optional)',
                  suffixIcon: IconButton(
                    tooltip: 'Generate barcode',
                    icon: const Icon(Icons.auto_awesome),
                    onPressed: onGenerateBarcode,
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            IconButton(
              tooltip: 'Print label',
              onPressed: onPrintLabel,
              icon: const Icon(Icons.print_outlined),
            ),
            if (canRemove) ...[
              const SizedBox(width: AppSpacing.sm),
              IconButton(
                tooltip: 'Remove variant',
                onPressed: onRemove,
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        Row(
          children: [
            if (showCost) ...[
              Expanded(
                child: _MoneyField(
                  controller: form.cost,
                  label: 'Cost price (Ks)',
                ),
              ),
              const SizedBox(width: AppSpacing.md),
            ],
            Expanded(
              child: _MoneyField(
                controller: form.price,
                label: 'Selling price (Ks)',
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: _MoneyField(
                controller: form.wholesale,
                label: 'Wholesale price (optional)',
                required: false,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: TextFormField(
                controller: form.lowStock,
                keyboardType: TextInputType.number,
                decoration:
                    const InputDecoration(labelText: 'Low-stock alert at'),
                validator: (value) =>
                    int.tryParse(value ?? '') == null ? 'Whole number' : null,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Switch(
              value: form.hasExpiry,
              onChanged: onExpiryChanged,
            ),
            const SizedBox(width: AppSpacing.sm),
            const Text('Tracks expiry'),
            const SizedBox(width: AppSpacing.lg),
            if (form.hasExpiry)
              OutlinedButton.icon(
                onPressed: onPickExpiry,
                icon: const Icon(Icons.event_outlined),
                label: Text(
                  form.expiryDate == null
                      ? 'Pick expiry date'
                      : 'Expires ${form.expiryDate!.year}-'
                          '${form.expiryDate!.month.toString().padLeft(2, '0')}-'
                          '${form.expiryDate!.day.toString().padLeft(2, '0')}',
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _MoneyField extends StatelessWidget {
  const _MoneyField({
    required this.controller,
    required this.label,
    this.required = true,
  });
  final TextEditingController controller;
  final String label;
  final bool required;

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: controller,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(labelText: label),
        validator: (value) {
          final text = (value ?? '').replaceAll(',', '').trim();
          if (text.isEmpty) return required ? 'Required' : null;
          final parsed = int.tryParse(text);
          if (parsed == null || parsed < 0) return 'Whole kyat amount';
          return null;
        },
      );
}
