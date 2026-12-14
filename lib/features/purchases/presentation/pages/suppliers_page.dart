import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../providers/purchase_providers.dart';

class SuppliersPage extends ConsumerWidget {
  const SuppliersPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionControllerProvider);
    final suppliers = ref.watch(suppliersProvider);
    final canManage = session.can(ZxPermission.managePurchases.code);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Suppliers',
          subtitle: 'People and companies you buy stock from.',
          action: canManage
              ? FilledButton.icon(
                  onPressed: () => _showSupplierDialog(context, ref),
                  icon: const Icon(Icons.add),
                  label: const Text('Add supplier'),
                )
              : null,
        ),
        const SizedBox(height: AppSpacing.lg),
        ZxSearchField(
          hint: 'Search suppliers',
          onChanged: (value) =>
              ref.read(supplierSearchProvider.notifier).setQuery(value),
        ),
        const SizedBox(height: AppSpacing.md),
        Expanded(
          child: suppliers.when(
            loading: () => const ZxLoading(),
            error: (error, _) => ZxEmptyState(
              title: 'Could not load suppliers',
              message: '$error',
              icon: Icons.error_outline,
            ),
            data: (rows) => rows.isEmpty
                ? const ZxEmptyState(
                    title: 'No suppliers yet',
                    message: 'Add a supplier to start recording purchases.',
                    icon: Icons.people_alt_outlined,
                  )
                : ListView.separated(
                    itemCount: rows.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, index) {
                      final supplier = rows[index];
                      return ZxCard(
                        child: Row(
                          children: [
                            const CircleAvatar(
                              child: Icon(Icons.storefront_outlined),
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    supplier.name,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium,
                                  ),
                                  if (supplier.contactName != null ||
                                      supplier.phone != null)
                                    Text(
                                      [
                                        if (supplier.contactName != null)
                                          supplier.contactName,
                                        if (supplier.phone != null)
                                          supplier.phone,
                                      ].join(' · '),
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall,
                                    ),
                                  const SizedBox(height: AppSpacing.xs),
                                  Text(
                                    '${supplier.purchaseCount} purchases · '
                                    'total ${Money(supplier.totalPurchasedMinor).format()} · '
                                    'returned ${Money(supplier.returnedMinor).format()} · '
                                    'balance ${Money(supplier.balanceMinor).format()}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }

  Future<void> _showSupplierDialog(BuildContext context, WidgetRef ref) async {
    final nameController = TextEditingController();
    final contactController = TextEditingController();
    final phoneController = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add supplier'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ZxTextField(controller: nameController, label: 'Supplier name'),
            const SizedBox(height: AppSpacing.sm),
            ZxTextField(
              controller: contactController,
              label: 'Contact person (optional)',
            ),
            const SizedBox(height: AppSpacing.sm),
            ZxTextField(
              controller: phoneController,
              label: 'Phone (optional)',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (result != true) return;
    final outcome = await ref.read(purchaseActionsProvider).createSupplier(
          name: nameController.text,
          contactName: contactController.text,
          phone: phoneController.text,
        );
    if (!context.mounted) return;
    outcome.fold(
      (failure) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failure.message)),
      ),
      (_) => ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Supplier added.')),
      ),
    );
  }
}
