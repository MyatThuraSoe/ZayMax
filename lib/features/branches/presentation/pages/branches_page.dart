import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../domain/entities/branch_entities.dart';
import '../providers/branch_providers.dart';

class BranchesPage extends ConsumerWidget {
  const BranchesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final branches = ref.watch(organizationBranchesProvider);
    final members = ref.watch(organizationMembersProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Branches',
          subtitle:
              'Create locations and control which branches employees can use.',
          action: FilledButton.icon(
            onPressed: () => _showBranchDialog(context, ref),
            icon: const Icon(Icons.add_business_outlined),
            label: const Text('Add branch'),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Expanded(
          child: ListView(
            children: [
              Text(
                'Business locations',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.sm),
              branches.when(
                loading: () => const ZxLoading(),
                error: (error, _) => ZxEmptyState(
                  title: 'Could not load branches',
                  message: '$error',
                  icon: Icons.error_outline,
                ),
                data: (rows) => rows.isEmpty
                    ? const ZxEmptyState(
                        title: 'No branches',
                        message: 'Create the first business location.',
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
                'Employee access',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Employees can see and operate only in their assigned branches. Owners always have access to every branch.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.sm),
              members.when(
                loading: () => const ZxLoading(),
                error: (error, _) => ZxEmptyState(
                  title: 'Could not load employees',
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
    final name = TextEditingController(text: branch?.name ?? '');
    final formKey = GlobalKey<FormState>();
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(branch == null ? 'Add branch' : 'Rename branch'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: name,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Branch name'),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Branch name is required.'
                : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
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
            child: const Text('Save'),
          ),
        ],
      ),
    );
    name.dispose();
    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(branch == null ? 'Branch created.' : 'Branch renamed.'),
        ),
      );
    }
  }
}

class _BranchCard extends ConsumerWidget {
  const _BranchCard({required this.branch});
  final BranchDetail branch;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ZxCard(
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
                  const Chip(label: Text('Main'))
                else if (!branch.isActive)
                  const Chip(label: Text('Closed')),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text('${branch.memberCount} assigned employees'),
            Text('${branch.stockUnits} stock units'),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _rename(context, ref),
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Rename'),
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
                    label: Text(branch.isActive ? 'Close' : 'Reopen'),
                  ),
              ],
            ),
          ],
        ),
      );

  Future<void> _rename(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController(text: branch.name);
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Rename branch'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Branch name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Rename'),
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
        const SnackBar(content: Text('Branch renamed.')),
      ),
    );
  }

  Future<void> _toggleActive(BuildContext context, WidgetRef ref) async {
    final target = !branch.isActive;
    final confirmed = target ||
        await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Close branch?'),
                content: const Text(
                  'Employees will no longer be able to use this branch. The branch must hold no stock.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Close branch'),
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
        SnackBar(content: Text(target ? 'Branch reopened.' : 'Branch closed.')),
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
    if (members.isEmpty) {
      return const ZxEmptyState(
        title: 'No employees',
        message: 'Employee accounts will appear here after they are created.',
        icon: Icons.groups_outlined,
      );
    }
    return Card(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columns: [
            const DataColumn(label: Text('Employee')),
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
                              ? 'Owner · all branches'
                              : '${member.username}${member.isActive ? '' : ' · Deactivated'}',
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
