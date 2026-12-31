import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../domain/entities/customer_entities.dart';
import '../providers/customer_providers.dart';

class CustomerEditorPage extends ConsumerStatefulWidget {
  const CustomerEditorPage({this.customerId, super.key});
  final String? customerId;

  @override
  ConsumerState<CustomerEditorPage> createState() => _CustomerEditorPageState();
}

class _CustomerEditorPageState extends ConsumerState<CustomerEditorPage> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _address = TextEditingController();
  final _creditLimit = TextEditingController(text: '0');
  var _loaded = false;
  var _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _address.dispose();
    _creditLimit.dispose();
    super.dispose();
  }

  void _load(CustomerDetail? detail) {
    if (_loaded || detail == null) return;
    _loaded = true;
    _name.text = detail.name;
    _phone.text = detail.phone ?? '';
    _email.text = detail.email ?? '';
    _address.text = detail.address ?? '';
    _creditLimit.text = detail.creditLimitMinor.toString();
  }

  Future<void> _save() async {
    final creditLimitMinor = int.tryParse(_creditLimit.text.trim());
    if (creditLimitMinor == null || creditLimitMinor < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a non-negative whole-number credit limit.'),
        ),
      );
      return;
    }
    setState(() => _saving = true);
    final result = await ref.read(customerActionsProvider).save(
          CustomerDraft(
            name: _name.text,
            phone: _phone.text,
            email: _email.text,
            address: _address.text,
            creditLimitMinor: creditLimitMinor,
          ),
          customerId: widget.customerId,
        );
    if (!mounted) return;
    setState(() => _saving = false);
    result.fold(
      (failure) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failure.message)),
      ),
      (id) => context.go('/customers/$id'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final detail = widget.customerId == null
        ? const AsyncValue<CustomerDetail?>.data(null)
        : ref.watch(customerDetailProvider(widget.customerId!));
    return detail.when(
      loading: () => const ZxLoading(),
      error: (error, _) => ZxEmptyState(
        title: 'Could not load customer',
        message: '$error',
      ),
      data: (customer) {
        _load(customer);
        return ListView(
          children: [
            PageHeader(
              title: customer == null ? 'New customer' : 'Edit customer',
              subtitle: 'Customer contact and delivery details.',
            ),
            const SizedBox(height: AppSpacing.xl),
            ZxCard(
              child: Column(
                children: [
                  ZxTextField(controller: _name, label: 'Name'),
                  const SizedBox(height: AppSpacing.md),
                  ZxTextField(controller: _phone, label: 'Phone'),
                  const SizedBox(height: AppSpacing.md),
                  ZxTextField(controller: _email, label: 'Email'),
                  const SizedBox(height: AppSpacing.md),
                  ZxTextField(controller: _address, label: 'Address'),
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    controller: _creditLimit,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Credit limit',
                      helperText:
                          '0 disables account credit. Amounts use the shop currency.',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.save_outlined),
                label: Text(_saving ? 'Saving...' : 'Save customer'),
              ),
            ),
          ],
        );
      },
    );
  }
}
