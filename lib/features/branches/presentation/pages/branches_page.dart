import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/entities/branch_entities.dart';
import '../providers/branch_providers.dart';

class BranchesPage extends ConsumerWidget {
  const BranchesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final branches = ref.watch(organizationBranchesProvider);
    final members = ref.watch(organizationMembersProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: l10n.navBranches,
          subtitle: l10n.branchesSubtitle,
          action: FilledButton.icon(
            onPressed: () => _showBranchDialog(context, ref),
            icon: const Icon(Icons.add_business_outlined),
            label: Text(l10n.addBranch),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Expanded(
          child: ListView(
            children: [
              Text(
                l10n.businessLocations,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.sm),
              branches.when(
                loading: () => const ZxLoading(),
                error: (error, _) => ZxEmptyState(
                  title: l10n.branchesLoadError,
                  message: '$error',
                  icon: Icons.error_outline,
                ),
                data: (rows) => rows.isEmpty
                    ? ZxEmptyState(
                        title: l10n.noBranches,
                        message: l10n.createFirstLocation,
                        icon: Icons.store_mall_directory_outlined,
                      )
                    : Wrap(
                        spacing: AppSpacing.md,
                        runSpacing: AppSpacing.md,
                        children: [
                          for (final branch in rows)
                            SizedBox(
                              width: 330,
                              child: _BranchCard(branch: branch),
                            ),
                        ],
                      ),
              ),
              const SizedBox(height: AppSpacing.xl),
              Text(
                l10n.employeeAccess,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                l10n.employeeBranchAccessHint,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.sm),
              members.when(
                loading: () => const ZxLoading(),
                error: (error, _) => ZxEmptyState(
                  title: l10n.employeesLoadError,
                  message: '$error',
                  icon: Icons.error_outline,
                ),
                data: (people) => branches.when(
                  loading: () => const ZxLoading(),
                  error: (error, _) => Text('$error'),
                  data: (locations) => _MembersTable(
                    members: people,
                    branches:
                        locations.where((branch) => branch.isActive).toList(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _showBranchDialog(
    BuildContext context,
    WidgetRef ref, {
    BranchDetail? branch,
  }) async {
    final l10n = AppLocalizations.of(context)!;
    final name = TextEditingController(text: branch?.name ?? '');
    final formKey = GlobalKey<FormState>();
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(branch == null ? l10n.addBranch : l10n.renameBranch),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: name,
            autofocus: true,
            decoration: InputDecoration(labelText: l10n.branchName),
            validator: (value) => value == null || value.trim().isEmpty
                ? l10n.branchNameRequired
                : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              final result = branch == null
                  ? await ref
                      .read(branchActionsProvider)
                      .create(name: name.text)
                  : await ref.read(branchActionsProvider).rename(
                        branchId: branch.id,
                        name: name.text,
                      );
              if (!context.mounted) return;
              result.fold(
                (failure) => ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(failure.message)),
                ),
                (_) => Navigator.pop(context, true),
              );
            },
            child: Text(l10n.save),
          ),
        ],
      ),
    );
    name.dispose();
    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content:
              Text(branch == null ? l10n.branchCreated : l10n.branchRenamed),
        ),
      );
    }
  }
}

class _BranchCard extends ConsumerWidget {
  const _BranchCard({required this.branch});
  final BranchDetail branch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    return ZxCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                branch.isActive
                    ? Icons.store_outlined
                    : Icons.store_mall_directory_outlined,
                color: branch.isActive
                    ? Theme.of(context).colorScheme.primary
                    : Theme.of(context).colorScheme.outline,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  branch.name,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (branch.isMain)
                Chip(label: Text(l10n.mainBranch))
              else if (!branch.isActive)
                Chip(label: Text(l10n.branchClosed)),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(l10n.assignedEmployees('${branch.memberCount}')),
          Text(l10n.stockUnitsCount('${branch.stockUnits}')),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            children: [
              OutlinedButton.icon(
                onPressed: () => _rename(context, ref),
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: Text(l10n.rename),
              ),
              if (!branch.isMain)
                TextButton.icon(
                  onPressed: () => _toggleActive(context, ref),
                  icon: Icon(
                    branch.isActive
                        ? Icons.block_outlined
                        : Icons.check_circle_outline,
                    size: 18,
                  ),
                  label: Text(branch.isActive ? l10n.close : l10n.reopen),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _rename(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context)!;
    final controller = TextEditingController(text: branch.name);
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.renameBranch),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(labelText: l10n.branchName),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: Text(l10n.rename),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value == null) return;
    final result = await ref.read(branchActionsProvider).rename(
          branchId: branch.id,
          name: value,
        );
    if (!context.mounted) return;
    result.fold(
      (failure) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failure.message)),
      ),
      (_) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.branchRenamed)),
      ),
    );
  }

  Future<void> _toggleActive(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context)!;
    final target = !branch.isActive;
    final confirmed = target ||
        await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                title: Text(l10n.branchClosePrompt),
                content: Text(l10n.branchCloseWarning),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: Text(l10n.cancel),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: Text(l10n.close),
                  ),
                ],
              ),
            ) ==
            true;
    if (!confirmed) return;

    final result = await ref.read(branchActionsProvider).setActive(
          branchId: branch.id,
          isActive: target,
        );
    if (!context.mounted) return;
    result.fold(
      (failure) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failure.message)),
      ),
      (_) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content:
                Text(target ? l10n.branchReopened : l10n.branchClosedNotice)),
      ),
    );
  }
}

class _MembersTable extends ConsumerWidget {
  const _MembersTable({required this.members, required this.branches});
  final List<BranchMember> members;
  final List<BranchDetail> branches;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    if (members.isEmpty) {
      return ZxEmptyState(
        title: l10n.noEmployees,
        message: l10n.employeesEmptyHint,
        icon: Icons.groups_outlined,
      );
    }
    return Card(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columns: [
            DataColumn(label: Text(l10n.employee)),
            for (final branch in branches) DataColumn(label: Text(branch.name)),
          ],
          rows: [
            for (final member in members)
              DataRow(
                cells: [
                  DataCell(
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(member.displayName),
                        Text(
                          member.isOwner
                              ? l10n.ownerAllBranches
                              : '${member.username}${member.isActive ? '' : ' · ${l10n.deactivated}'}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  for (final branch in branches)
                    DataCell(
                      Checkbox(
                        value: member.hasBranch(branch.id),
                        onChanged: member.isOwner || !member.isActive
                            ? null
                            : (checked) async {
                                final next = {...member.branchIds};
                                if (checked == true) {
                                  next.add(branch.id);
                                } else {
                                  next.remove(branch.id);
                                }
                                final result = await ref
                                    .read(branchActionsProvider)
                                    .setMemberBranches(
                                      membershipId: member.membershipId,
                                      branchIds: next,
                                    );
                                if (!context.mounted) return;
                                result.fold(
                                  (failure) => ScaffoldMessenger.of(context)
                                      .showSnackBar(
                                    SnackBar(content: Text(failure.message)),
                                  ),
                                  (_) {},
                                );
                              },
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
