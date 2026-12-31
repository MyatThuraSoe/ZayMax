import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/undo/undo_service.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../domain/entities/purchase_entities.dart';
import '../providers/purchase_providers.dart';

class SuppliersPage extends ConsumerWidget {
  const SuppliersPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final session = ref.watch(sessionControllerProvider);
    final suppliers = ref.watch(supplierManagementProvider);
    final canManage = session.can(ZxPermission.managePurchases.code);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: l10n.suppliers,
          subtitle: l10n.suppliersSubtitle,
          action: canManage
              ? FilledButton.icon(
                  onPressed: () => _showSupplierDialog(context, ref),
                  icon: const Icon(Icons.add),
                  label: Text(l10n.addSupplier),
                )
              : null,
        ),
        const SizedBox(height: AppSpacing.lg),
        ZxSearchField(
          hint: l10n.searchSuppliers,
          onChanged: (value) =>
              ref.read(supplierSearchProvider.notifier).setQuery(value),
        ),
        const SizedBox(height: AppSpacing.md),
        Expanded(
          child: suppliers.when(
            loading: () => const ZxLoading(),
            error: (error, _) => ZxEmptyState(
              title: l10n.suppliersLoadError,
              message: '$error',
              icon: Icons.error_outline,
            ),
            data: (rows) => rows.isEmpty
                ? ZxEmptyState(
                    title: l10n.noSuppliersYet,
                    message: l10n.suppliersEmptyHint,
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
                                    style:
                                        Theme.of(context).textTheme.titleMedium,
                                  ),
                                  if (supplier.contactName != null ||
                                      supplier.phone != null ||
                                      supplier.email != null)
                                    Text(
                                      [
                                        if (supplier.contactName != null)
                                          supplier.contactName,
                                        if (supplier.phone != null)
                                          supplier.phone,
                                        if (supplier.email != null)
                                          supplier.email,
                                      ].join(' · '),
                                      style:
                                          Theme.of(context).textTheme.bodySmall,
                                    ),
                                  const SizedBox(height: AppSpacing.xs),
                                  Text(
                                    l10n.supplierPurchaseSummary(
                                      supplier.purchaseCount,
                                      Money(supplier.totalPurchasedMinor)
                                          .format(),
                                      Money(supplier.returnedMinor).format(),
                                      Money(supplier.balanceMinor).format(),
                                    ),
                                    style:
                                        Theme.of(context).textTheme.bodySmall,
                                  ),
                                  if (supplier.address != null)
                                    Text(
                                      supplier.address!,
                                      style:
                                          Theme.of(context).textTheme.bodySmall,
                                    ),
                                ],
                              ),
                            ),
                            if (!supplier.isActive) ...[
                              const SizedBox(width: AppSpacing.sm),
                              Chip(label: Text(l10n.supplierStatusInactive)),
                            ],
                            if (canManage) ...[
                              IconButton(
                                tooltip: l10n.editSupplier,
                                onPressed: () => _showSupplierDialog(
                                  context,
                                  ref,
                                  supplier: supplier,
                                ),
                                icon: const Icon(Icons.edit_outlined),
                              ),
                              IconButton(
                                tooltip: supplier.isActive
                                    ? l10n.deactivateSupplier
                                    : l10n.reactivateSupplier,
                                onPressed: () => _setSupplierActive(
                                  context,
                                  ref,
                                  supplier,
                                  !supplier.isActive,
                                ),
                                icon: Icon(
                                  supplier.isActive
                                      ? Icons.archive_outlined
                                      : Icons.unarchive_outlined,
                                ),
                              ),
                              IconButton(
                                tooltip: l10n.delete,
                                onPressed: () => showUndoDeleteSnackBar(
                                  context: context,
                                  ref: ref,
                                  key: 'supplier:${supplier.id}',
                                  message: l10n.deletedItem(supplier.name),
                                  commit: () => ref
                                      .read(purchaseActionsProvider)
                                      .deleteSupplier(supplier.id),
                                  restore: () => ref
                                      .read(purchaseActionsProvider)
                                      .restoreSupplier(supplier.id),
                                ),
                                icon: const Icon(Icons.delete_outline),
                              ),
                            ],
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

  Future<void> _showSupplierDialog(
    BuildContext context,
    WidgetRef ref, {
    SupplierSummary? supplier,
  }) async {
    final l10n = AppLocalizations.of(context)!;
    final nameController = TextEditingController(text: supplier?.name);
    final contactController =
        TextEditingController(text: supplier?.contactName);
    final phoneController = TextEditingController(text: supplier?.phone);
    final emailController = TextEditingController(text: supplier?.email);
    final addressController = TextEditingController(text: supplier?.address);
    try {
      final result = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(
            supplier == null ? l10n.addSupplierTitle : l10n.editSupplierTitle,
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ZxTextField(
                  controller: nameController,
                  label: l10n.supplierName,
                ),
                const SizedBox(height: AppSpacing.sm),
                ZxTextField(
                  controller: contactController,
                  label: l10n.supplierContactPerson,
                ),
                const SizedBox(height: AppSpacing.sm),
                ZxTextField(
                  controller: phoneController,
                  label: '${l10n.phone} (optional)',
                ),
                const SizedBox(height: AppSpacing.sm),
                ZxTextField(
                  controller: emailController,
                  label: '${l10n.email} (optional)',
                ),
                const SizedBox(height: AppSpacing.sm),
                ZxTextField(
                  controller: addressController,
                  label: '${l10n.address} (optional)',
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(l10n.save),
            ),
          ],
        ),
      );
      if (result != true) return;
      if (!context.mounted) return;
      final actions = ref.read(purchaseActionsProvider);
      final outcome = supplier == null
          ? await actions.createSupplier(
              name: nameController.text,
              contactName: contactController.text,
              phone: phoneController.text,
              email: emailController.text,
              address: addressController.text,
            )
          : await actions.updateSupplier(
              supplierId: supplier.id,
              name: nameController.text,
              contactName: contactController.text,
              phone: phoneController.text,
              email: emailController.text,
              address: addressController.text,
            );
      if (!context.mounted) return;
      outcome.fold(
        (failure) => ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(failure.message)),
        ),
        (_) => ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              supplier == null
                  ? l10n.supplierAddedMessage
                  : l10n.supplierUpdatedMessage,
            ),
          ),
        ),
      );
    } finally {
      nameController.dispose();
      contactController.dispose();
      phoneController.dispose();
      emailController.dispose();
      addressController.dispose();
    }
  }

  Future<void> _setSupplierActive(
    BuildContext context,
    WidgetRef ref,
    SupplierSummary supplier,
    bool isActive,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          isActive
              ? l10n.supplierReactivateTitle
              : l10n.supplierDeactivateTitle,
        ),
        content: Text(
          isActive
              ? l10n.supplierReactivateMessage
              : l10n.supplierDeactivateMessage,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(
              isActive ? l10n.reactivateSupplier : l10n.deactivateSupplier,
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    if (!context.mounted) return;
    final result = await ref.read(purchaseActionsProvider).setSupplierActive(
          supplierId: supplier.id,
          isActive: isActive,
        );
    if (!context.mounted) return;
    result.fold(
      (failure) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failure.message)),
      ),
      (_) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isActive
                ? l10n.supplierReactivatedMessage
                : l10n.supplierDeactivatedMessage,
          ),
        ),
      ),
    );
  }
}
