import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/entities/shop_info_entities.dart';
import '../providers/shop_info_providers.dart';

class ShopInfoPage extends ConsumerWidget {
  const ShopInfoPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final shopInfo = ref.watch(shopInfoProvider);
    return shopInfo.when(
      loading: () => const ZxLoading(),
      error: (error, _) => ZxEmptyState(
        title: l10n.shopInformationLoadError,
        message: '$error',
        icon: Icons.storefront_outlined,
      ),
      data: (info) => info == null
          ? ZxEmptyState(
              title: l10n.shopNotFound,
              message: l10n.selectBusinessToEditShop,
              icon: Icons.storefront_outlined,
            )
          : _ShopInfoForm(
              key: ValueKey(
                '${info.id}:${info.name}:${info.currencyCode}:${info.logoPath}',
              ),
              info: info,
            ),
    );
  }
}

class _ShopInfoForm extends ConsumerStatefulWidget {
  const _ShopInfoForm({required this.info, super.key});

  final ShopInfo info;

  @override
  ConsumerState<_ShopInfoForm> createState() => _ShopInfoFormState();
}

class _ShopInfoFormState extends ConsumerState<_ShopInfoForm> {
  late final TextEditingController _name;
  late final TextEditingController _address;
  late final TextEditingController _phone;
  late final TextEditingController _email;
  late final TextEditingController _tax;
  late final TextEditingController _discountValue;
  late ShopType _shopType;
  late String _currency;
  late bool _discountEnabled;
  late ShopDiscountType _discountType;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.info.name);
    _address = TextEditingController(text: widget.info.address ?? '');
    _phone = TextEditingController(text: widget.info.phone ?? '');
    _email = TextEditingController(text: widget.info.email ?? '');
    _tax = TextEditingController(
      text: widget.info.taxPercentage.toStringAsFixed(4),
    );
    _discountValue = TextEditingController(
      text: widget.info.discountValue.toString(),
    );
    _shopType = widget.info.shopType;
    _currency = widget.info.currencyCode;
    _discountEnabled = widget.info.discountEnabled;
    _discountType = widget.info.discountType;
  }

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    _phone.dispose();
    _email.dispose();
    _tax.dispose();
    _discountValue.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return ListView(
      children: [
        PageHeader(
          title: l10n.shopInfoTitle,
          subtitle: l10n.shopInfoSubtitle,
          action: FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.save_outlined),
            label: Text(_saving ? l10n.saving : l10n.save),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        ZxCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.shopDetails,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.lg),
              TextField(
                controller: _name,
                decoration: InputDecoration(labelText: l10n.shopName),
              ),
              const SizedBox(height: AppSpacing.md),
              DropdownButtonFormField<ShopType>(
                initialValue: _shopType,
                decoration: InputDecoration(labelText: l10n.shopType),
                items: [
                  for (final type in ShopType.values)
                    DropdownMenuItem(
                      value: type,
                      child: Text(type.label),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _shopType = value);
                },
              ),
              const SizedBox(height: AppSpacing.md),
              DropdownButtonFormField<String>(
                initialValue: _currency,
                decoration: InputDecoration(labelText: l10n.currency),
                items: const [
                  DropdownMenuItem(value: 'MMK', child: Text('Myanmar Kyat')),
                  DropdownMenuItem(value: 'USD', child: Text('US Dollar')),
                  DropdownMenuItem(value: 'EUR', child: Text('Euro')),
                  DropdownMenuItem(value: 'GBP', child: Text('British Pound')),
                  DropdownMenuItem(value: 'THB', child: Text('Thai Baht')),
                  DropdownMenuItem(
                    value: 'SGD',
                    child: Text('Singapore Dollar'),
                  ),
                  DropdownMenuItem(value: 'INR', child: Text('Indian Rupee')),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _currency = value);
                },
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: _tax,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: l10n.taxPercentage,
                  suffixText: '%',
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: _address,
                minLines: 2,
                maxLines: 4,
                decoration: InputDecoration(labelText: l10n.address),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: _phone,
                decoration: InputDecoration(labelText: l10n.phone),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: _email,
                decoration: InputDecoration(labelText: l10n.email),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        ZxCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.discountDefaults,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.sm),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.enableShopDiscount),
                value: _discountEnabled,
                onChanged: (value) => setState(() => _discountEnabled = value),
              ),
              if (_discountEnabled) ...[
                DropdownButtonFormField<ShopDiscountType>(
                  initialValue: _discountType,
                  decoration: InputDecoration(labelText: l10n.discountType),
                  items: [
                    for (final type in ShopDiscountType.values)
                      DropdownMenuItem(
                        value: type,
                        child: Text(type.label),
                      ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _discountType = value);
                    }
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: _discountValue,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: _discountType == ShopDiscountType.percentage
                        ? l10n.discountPercentage
                        : l10n.discountValue,
                    suffixText: _discountType == ShopDiscountType.percentage
                        ? '%'
                        : null,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        ZxCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.shopLogo,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.md),
              if (widget.info.logoPath != null &&
                  File(widget.info.logoPath!).existsSync())
                Image.file(
                  File(widget.info.logoPath!),
                  height: 120,
                  fit: BoxFit.contain,
                )
              else
                const Icon(Icons.storefront_outlined, size: 80),
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: AppSpacing.sm,
                children: [
                  OutlinedButton.icon(
                    onPressed: _chooseLogo,
                    icon: const Icon(Icons.upload_outlined),
                    label: Text(l10n.chooseLogo),
                  ),
                  if (widget.info.logoPath != null)
                    TextButton.icon(
                      onPressed: _removeLogo,
                      icon: const Icon(Icons.delete_outline),
                      label: Text(l10n.removeLogo),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context)!;
    final tax = double.tryParse(_tax.text.trim());
    final discount = double.tryParse(_discountValue.text.trim());
    if (_name.text.trim().isEmpty) {
      _notify(l10n.shopNameRequired);
      return;
    }
    if (tax == null || tax < 0 || tax > 100) {
      _notify(l10n.taxRangeError);
      return;
    }
    if (_discountEnabled &&
        (discount == null ||
            discount < 0 ||
            (_discountType == ShopDiscountType.percentage && discount > 100))) {
      _notify(l10n.validDiscountError);
      return;
    }
    setState(() => _saving = true);
    final result = await ref.read(shopInfoActionsProvider).save(
          ShopInfoDraft(
            name: _name.text,
            shopType: _shopType,
            currencyCode: _currency,
            taxPercentage: tax,
            discountEnabled: _discountEnabled,
            discountType: _discountType,
            discountValue: _discountEnabled ? discount ?? 0 : 0,
            address: _address.text,
            phone: _phone.text,
            email: _email.text,
          ),
        );
    if (!mounted) return;
    setState(() => _saving = false);
    result.fold(
      (failure) => _notify(failure.message),
      (_) => _notify(l10n.shopInformationSaved),
    );
  }

  Future<void> _chooseLogo() async {
    final l10n = AppLocalizations.of(context)!;
    final file = await openFile(
      acceptedTypeGroups: [
        XTypeGroup(
          label: l10n.images,
          extensions: const ['png', 'jpg', 'jpeg'],
        ),
      ],
    );
    if (file == null || !mounted) return;
    final result = await ref.read(shopInfoActionsProvider).saveLogo(file.path);
    if (!mounted) return;
    result.fold(
      (failure) => _notify(failure.message),
      (_) => _notify(l10n.shopLogoUpdated),
    );
  }

  Future<void> _removeLogo() async {
    final result = await ref.read(shopInfoActionsProvider).removeLogo();
    if (!mounted) return;
    result.fold(
      (failure) => _notify(failure.message),
      (_) => _notify(AppLocalizations.of(context)!.shopLogoRemoved),
    );
  }

  void _notify(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }
}
