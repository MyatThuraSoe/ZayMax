import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../core/utils/result.dart';
import '../../../authentication/domain/entities/session_entities.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../domain/entities/branch_entities.dart';
import '../providers/branch_providers.dart';

final _organizationRolesProvider =
    FutureProvider.family<List<RoleSummary>, String>((ref, organizationId) {
  return ref.watch(authRepositoryProvider).rolesFor(organizationId);
});

Future<void> showEmployeeManagementDialog(
  BuildContext context,
  WidgetRef ref,
) =>
    showDialog<void>(
      context: context,
      builder: (_) => const _EmployeeManagementDialog(),
    );

class _EmployeeManagementDialog extends ConsumerStatefulWidget {
  const _EmployeeManagementDialog();

  @override
  ConsumerState<_EmployeeManagementDialog> createState() =>
      _EmployeeManagementDialogState();
}

class _EmployeeManagementDialogState
    extends ConsumerState<_EmployeeManagementDialog> {
  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionControllerProvider);
    final organizationId = session.business?.id;
    if (organizationId == null) {
      return const AlertDialog(content: Text('No active business.'));
    }
    final people = ref.watch(organizationMembersProvider);
    final branchRows = ref.watch(organizationBranchesProvider);
    final roles = ref.watch(_organizationRolesProvider(organizationId));

    return AlertDialog(
      title: const Text('Employee accounts'),
      content: SizedBox(
        width: 900,
        height: 620,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child:
                      Text('Manage login accounts, roles, and branch access.'),
                ),
                FilledButton.icon(
                  onPressed: session.can(ZxPermission.manageEmployees.code)
                      ? () => _createEmployee(
                            organizationId,
                            branchRows.value ?? const [],
                            roles.value ?? const [],
                          )
                      : null,
                  icon: const Icon(Icons.person_add_alt_1),
                  label: const Text('Add employee'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Expanded(
              child: people.when(
                loading: () => const ZxLoading(),
                error: (error, _) => ZxEmptyState(
                  title: 'Could not load employees',
                  message: '$error',
                ),
                data: (members) => branchRows.when(
                  loading: () => const ZxLoading(),
                  error: (error, _) => Text('$error'),
                  data: (branches) => roles.when(
                    loading: () => const ZxLoading(),
                    error: (error, _) => Text('$error'),
                    data: (availableRoles) => members.isEmpty
                        ? const ZxEmptyState(
                            title: 'No employees',
                            message:
                                'Create an employee account to grant access.',
                            icon: Icons.groups_outlined,
                          )
                        : ListView.separated(
                            itemCount: members.length,
                            separatorBuilder: (_, __) => const Divider(),
                            itemBuilder: (context, index) => _memberRow(
                              members[index],
                              branches
                                  .where((branch) => branch.isActive)
                                  .toList(),
                              availableRoles,
                              organizationId,
                            ),
                          ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Done'),
        ),
      ],
    );
  }

  Widget _memberRow(
    BranchMember member,
    List<BranchDetail> branches,
    List<RoleSummary> roles,
    String organizationId,
  ) {
    final session = ref.read(sessionControllerProvider);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        member.displayName,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(member.username),
                          Chip(
                            label: Text(
                              member.isActive ? 'Active' : 'Inactive',
                            ),
                          ),
                          if (member.lockedUntil != null &&
                              member.lockedUntil!.isAfter(DateTime.now()))
                            Chip(
                              avatar: const Icon(Icons.lock_outline, size: 16),
                              label: Text(
                                'Locked ${((member.lockedUntil!.difference(DateTime.now()).inSeconds + 59) ~/ 60)} min',
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (member.isOwner)
                  const Chip(label: Text('Owner'))
                else ...[
                  SizedBox(
                    width: 190,
                    child: DropdownButtonFormField<String>(
                      initialValue:
                          roles.any((role) => role.id == member.roleId)
                              ? member.roleId
                              : null,
                      decoration: const InputDecoration(labelText: 'Role'),
                      items: [
                        for (final role in roles)
                          DropdownMenuItem(
                            value: role.id,
                            child: Text(role.name),
                          ),
                      ],
                      onChanged: !member.isActive ||
                              !session.can(ZxPermission.manageEmployees.code)
                          ? null
                          : (roleId) {
                              if (roleId != null && roleId != member.roleId) {
                                _assignRole(member, roleId, organizationId);
                              }
                            },
                    ),
                  ),
                  if (session.can(ZxPermission.manageEmployees.code)) ...[
                    IconButton(
                      tooltip: 'Sales statistics',
                      onPressed: () => _showStats(member, organizationId),
                      icon: const Icon(Icons.insights_outlined),
                    ),
                    if (member.lockedUntil != null &&
                        member.lockedUntil!.isAfter(DateTime.now()))
                      IconButton(
                        tooltip: 'Unlock employee',
                        onPressed: () => _unlock(member, organizationId),
                        icon: const Icon(Icons.lock_open_outlined),
                      ),
                    IconButton(
                      tooltip: 'Reset password',
                      onPressed: () => _resetPassword(member, organizationId),
                      icon: const Icon(Icons.lock_reset),
                    ),
                    IconButton(
                      tooltip: 'Deactivate account',
                      onPressed: !member.isActive
                          ? null
                          : () => _deactivate(member, organizationId),
                      icon: const Icon(Icons.person_off_outlined),
                    ),
                  ],
                ],
              ],
            ),
            if (!member.isOwner) ...[
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.md,
                runSpacing: 0,
                children: [
                  for (final branch in branches)
                    SizedBox(
                      width: 170,
                      child: CheckboxListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title:
                            Text(branch.name, overflow: TextOverflow.ellipsis),
                        value: member.branchIds.contains(branch.id),
                        onChanged: member.isActive &&
                                (session.can(
                                      ZxPermission.manageEmployees.code,
                                    ) ||
                                    session
                                        .can(ZxPermission.manageBranches.code))
                            ? (checked) => _assignBranch(
                                  member,
                                  branch.id,
                                  checked == true,
                                )
                            : null,
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _createEmployee(
    String organizationId,
    List<BranchDetail> branches,
    List<RoleSummary> roles,
  ) async {
    if (branches.where((branch) => branch.isActive).isEmpty || roles.isEmpty) {
      _notify('Create an active branch and role before adding employees.');
      return;
    }
    final name = TextEditingController();
    final username = TextEditingController();
    final password = TextEditingController();
    final formKey = GlobalKey<FormState>();
    var roleId = roles.first.id;
    final branchIds = <String>{
      branches.firstWhere((branch) => branch.isActive).id,
    };
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Create employee account'),
          content: SizedBox(
            width: 460,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _textField(name, 'Employee name'),
                    _textField(username, 'Username'),
                    _textField(password, 'Initial password', obscure: true),
                    DropdownButtonFormField<String>(
                      initialValue: roleId,
                      decoration: const InputDecoration(labelText: 'Role'),
                      items: [
                        for (final role in roles)
                          DropdownMenuItem(
                            value: role.id,
                            child: Text(role.name),
                          ),
                      ],
                      onChanged: (value) {
                        if (value != null) setDialogState(() => roleId = value);
                      },
                    ),
                    const SizedBox(height: AppSpacing.md),
                    for (final branch
                        in branches.where((branch) => branch.isActive))
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(branch.name),
                        value: branchIds.contains(branch.id),
                        onChanged: (checked) => setDialogState(() {
                          if (checked == true) {
                            branchIds.add(branch.id);
                          } else {
                            branchIds.remove(branch.id);
                          }
                        }),
                      ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                if (!formKey.currentState!.validate() || branchIds.isEmpty) {
                  return;
                }
                final session = ref.read(sessionControllerProvider);
                final result =
                    await ref.read(authRepositoryProvider).createEmployee(
                          callerUserId: session.user!.id,
                          organizationId: organizationId,
                          displayName: name.text,
                          username: username.text,
                          password: password.text,
                          roleId: roleId,
                          branchIds: branchIds,
                        );
                if (!dialogContext.mounted) return;
                result.fold(
                  (failure) => ScaffoldMessenger.of(dialogContext).showSnackBar(
                    SnackBar(content: Text(failure.message)),
                  ),
                  (_) => Navigator.pop(dialogContext, true),
                );
              },
              child: const Text('Create account'),
            ),
          ],
        ),
      ),
    );
    name.dispose();
    username.dispose();
    password.dispose();
    if (saved == true) _refreshMembers();
  }

  Future<void> _assignRole(
    BranchMember member,
    String roleId,
    String organizationId,
  ) async {
    final session = ref.read(sessionControllerProvider);
    final result = await ref.read(authRepositoryProvider).assignEmployeeRole(
          callerUserId: session.user!.id,
          organizationId: organizationId,
          membershipId: member.membershipId,
          roleId: roleId,
        );
    _handleResult(result);
    if (result is Success<void>) _refreshMembers();
  }

  Future<void> _assignBranch(
    BranchMember member,
    String branchId,
    bool assign,
  ) async {
    final branches = {...member.branchIds};
    if (assign) {
      branches.add(branchId);
    } else {
      branches.remove(branchId);
    }
    final result = await ref.read(branchActionsProvider).setMemberBranches(
          membershipId: member.membershipId,
          branchIds: branches,
        );
    _handleResult(result);
    if (result is Success<void>) _refreshMembers();
  }

  Future<void> _unlock(BranchMember member, String organizationId) async {
    final session = ref.read(sessionControllerProvider);
    final result = await ref.read(authRepositoryProvider).unlockEmployee(
          callerUserId: session.user!.id,
          organizationId: organizationId,
          membershipId: member.membershipId,
        );
    _handleResult(result);
    if (result is Success<void>) _refreshMembers();
  }

  Future<void> _showStats(BranchMember member, String organizationId) async {
    final session = ref.read(sessionControllerProvider);
    final result = await ref.read(authRepositoryProvider).employeeSalesStats(
          callerUserId: session.user!.id,
          organizationId: organizationId,
          employeeUserId: member.userId,
        );
    EmployeeSalesStats? stats;
    String? error;
    result.fold((failure) => error = failure.message, (value) => stats = value);
    if (!mounted) return;
    if (error != null || stats == null) {
      _notify(error ?? 'Employee statistics could not be loaded.');
      return;
    }
    final value = stats!;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${member.displayName} · Sales statistics'),
        content: SizedBox(
          width: 680,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  _EmployeeKpi(
                    label: 'Total sales',
                    value: '${value.totalCount}',
                  ),
                  _EmployeeKpi(
                    label: 'Total revenue',
                    value: Money(value.totalRevenueMinor).format(),
                  ),
                  _EmployeeKpi(
                    label: 'Today’s sales',
                    value: '${value.todayCount}',
                  ),
                  _EmployeeKpi(
                    label: 'Today’s revenue',
                    value: Money(value.todayRevenueMinor).format(),
                    highlight: true,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Recent sales',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.xs),
              if (value.recentSales.isEmpty)
                const Text('No completed sales for this employee.')
              else
                ...value.recentSales.map(
                  (sale) => ListTile(
                    dense: true,
                    title: Text(sale.receiptNumber),
                    subtitle: Text('${sale.completedAt}'),
                    trailing: Text(Money(sale.totalMinor).format()),
                    onTap: () {
                      Navigator.pop(context);
                      GoRouter.of(context).go('/sales/${sale.id}');
                    },
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  Future<void> _deactivate(BranchMember member, String organizationId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Deactivate employee?'),
        content: Text(
          '${member.displayName} will no longer be able to use this business.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Deactivate'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final session = ref.read(sessionControllerProvider);
    final result = await ref.read(authRepositoryProvider).deactivateEmployee(
          callerUserId: session.user!.id,
          organizationId: organizationId,
          membershipId: member.membershipId,
        );
    _handleResult(result);
    if (result is Success<void>) _refreshMembers();
  }

  Future<void> _resetPassword(
    BranchMember member,
    String organizationId,
  ) async {
    final password = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Reset ${member.displayName}’s password'),
        content: TextField(
          controller: password,
          obscureText: true,
          decoration:
              const InputDecoration(labelText: 'New password (8+ characters)'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Reset password'),
          ),
        ],
      ),
    );
    if (saved != true) {
      password.dispose();
      return;
    }
    final session = ref.read(sessionControllerProvider);
    final result = await ref.read(authRepositoryProvider).resetEmployeePassword(
          callerUserId: session.user!.id,
          organizationId: organizationId,
          membershipId: member.membershipId,
          newPassword: password.text,
        );
    password.dispose();
    _handleResult(result);
  }

  void _refreshMembers() => ref.invalidate(organizationMembersProvider);

  void _handleResult(Result<void> result) {
    result.fold(
      (failure) => _notify(failure.message),
      (_) => _notify('Employee access updated.'),
    );
  }

  void _notify(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }
}

class _EmployeeKpi extends StatelessWidget {
  const _EmployeeKpi({
    required this.label,
    required this.value,
    this.highlight = false,
  });
  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) => Container(
        width: 145,
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          border: Border.all(
            color: highlight
                ? Theme.of(context).colorScheme.primary
                : Theme.of(context).dividerColor,
            width: highlight ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 4),
            Text(value, style: Theme.of(context).textTheme.titleMedium),
          ],
        ),
      );
}

Widget _textField(
  TextEditingController controller,
  String label, {
  bool obscure = false,
}) =>
    Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: TextFormField(
        controller: controller,
        obscureText: obscure,
        decoration: InputDecoration(labelText: label),
        validator: (value) {
          if (value == null || value.trim().isEmpty) return 'Required';
          if (obscure && value.length < 8) return 'Use at least 8 characters';
          return null;
        },
      ),
    );
