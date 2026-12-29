import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../core/permissions/permissions.dart';
import '../../features/authentication/presentation/providers/auth_providers.dart';
import '../../features/branches/presentation/pages/employee_management_dialog.dart';
import '../theme/app_theme.dart';

class AppShell extends ConsumerStatefulWidget {
  const AppShell({
    required this.currentLocation,
    required this.child,
    super.key,
  });

  final String currentLocation;
  final Widget child;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell>
    with WidgetsBindingObserver {
  static const _idleTimeout = Duration(minutes: 10);
  bool _showMenuLabels = true;
  Timer? _idleTimer;
  DateTime _lastActivity = DateTime.now();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _resetIdleTimer();
  }

  @override
  void dispose() {
    _idleTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (DateTime.now().difference(_lastActivity) >= _idleTimeout) {
        ref.read(sessionControllerProvider.notifier).lock();
      } else {
        _resetIdleTimer();
      }
    }
  }

  void _resetIdleTimer() {
    _lastActivity = DateTime.now();
    _idleTimer?.cancel();
    _idleTimer = Timer(_idleTimeout, () {
      ref.read(sessionControllerProvider.notifier).lock();
    });
  }

  Future<bool> _unlock(String password) =>
      ref.read(sessionControllerProvider.notifier).reauthenticate(password);

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionControllerProvider);
    final wide =
        MediaQuery.sizeOf(context).width >= AppConstants.desktopBreakpoint;
    final items = <_NavDestination>[
      const _NavDestination(
        '/dashboard',
        'Dashboard',
        Icons.dashboard_outlined,
      ),
      if (session.can(ZxPermission.processSales.code))
        const _NavDestination('/pos', 'POS', Icons.point_of_sale_outlined),
      if (session.can(ZxPermission.processSales.code) ||
          session.can(ZxPermission.viewReports.code) ||
          session.can(ZxPermission.refundTransactions.code))
        const _NavDestination(
          '/sales',
          'Sales',
          Icons.receipt_long_outlined,
        ),
      if (session.can(ZxPermission.manageOrders.code))
        const _NavDestination(
          '/orders',
          'Orders',
          Icons.shopping_bag_outlined,
        ),
      if (session.can(ZxPermission.manageDeliveries.code))
        const _NavDestination(
          '/deliveries',
          'Deliveries',
          Icons.delivery_dining_outlined,
        ),
      if (session.can(ZxPermission.viewCustomers.code))
        const _NavDestination(
          '/customers',
          'Customers',
          Icons.people_outline,
        ),
      if (session.can(ZxPermission.managePurchases.code))
        const _NavDestination(
          '/purchases',
          'Purchases',
          Icons.local_shipping_outlined,
        ),
      if (session.can(ZxPermission.viewProducts.code))
        const _NavDestination(
          '/products',
          'Products',
          Icons.inventory_2_outlined,
        ),
      if (session.can(ZxPermission.viewInventory.code))
        const _NavDestination(
          '/inventory',
          'Inventory',
          Icons.warehouse_outlined,
        ),
      if (session.can(ZxPermission.manageExpenses.code))
        const _NavDestination(
          '/expenses',
          'Expenses',
          Icons.payments_outlined,
        ),
      if (session.can(ZxPermission.viewReports.code) ||
          session.can(ZxPermission.viewAccounting.code))
        const _NavDestination(
          '/reports',
          'Reports',
          Icons.bar_chart_outlined,
        ),
      if (session.can(ZxPermission.viewAccounting.code))
        const _NavDestination(
          '/accounting',
          'Accounting',
          Icons.account_balance_outlined,
        ),
      if (session.can(ZxPermission.manageBranches.code))
        const _NavDestination(
          '/settings/branches',
          'Branches',
          Icons.store_mall_directory_outlined,
        ),
      if (session.can(ZxPermission.manageSettings.code))
        const _NavDestination(
          '/settings/shop-info',
          'Shop info',
          Icons.storefront_outlined,
        ),
      if (session.can(ZxPermission.manageSettings.code))
        const _NavDestination(
          '/settings/maintenance',
          'Maintenance',
          Icons.settings_outlined,
        ),
      const _NavDestination(
        '/settings/app-info',
        'App info',
        Icons.info_outline,
      ),
    ];
    final selected = items.indexWhere(
      (item) =>
          widget.currentLocation == item.route ||
          widget.currentLocation.startsWith('${item.route}/'),
    );
    final navigation = SizedBox(
      width: _showMenuLabels ? 240 : 76,
      child: Material(
        color: Theme.of(context).colorScheme.surface,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
                  for (var index = 0; index < items.length; index++)
                    Tooltip(
                      message: items[index].label,
                      child: ListTile(
                        selected: index == selected,
                        leading: Icon(items[index].icon),
                        title:
                            _showMenuLabels ? Text(items[index].label) : null,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: _showMenuLabels ? 16 : 24,
                        ),
                        minLeadingWidth: 24,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        onTap: () => context.go(items[index].route),
                      ),
                    ),
                ],
              ),
            ),
            const Divider(height: 1),
            Tooltip(
              message:
                  _showMenuLabels ? 'Hide menu labels' : 'Show menu labels',
              child: ListTile(
                leading: Icon(
                  _showMenuLabels ? Icons.chevron_left : Icons.chevron_right,
                ),
                title: _showMenuLabels ? const Text('Hide labels') : null,
                contentPadding: EdgeInsets.symmetric(
                  horizontal: _showMenuLabels ? 16 : 24,
                ),
                minLeadingWidth: 24,
                onTap: () => setState(() => _showMenuLabels = !_showMenuLabels),
              ),
            ),
          ],
        ),
      ),
    );
    return Listener(
      onPointerDown: (_) => _resetIdleTimer(),
      onPointerSignal: (_) => _resetIdleTimer(),
      child: Focus(
        onKeyEvent: (_, __) {
          _resetIdleTimer();
          return KeyEventResult.ignored;
        },
        child: Stack(
          children: [
            Scaffold(
              appBar: AppBar(
                title: Text(session.business?.name ?? 'ZayMax'),
                actions: [
                  if (session.allowedBranches.length > 1)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: session.branch?.id,
                          items: [
                            for (final branch in session.allowedBranches)
                              DropdownMenuItem(
                                value: branch.id,
                                child: Text(branch.name),
                              ),
                          ],
                          onChanged: (branchId) {
                            if (branchId != null) {
                              ref
                                  .read(sessionControllerProvider.notifier)
                                  .selectBranch(branchId);
                            }
                          },
                        ),
                      ),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Center(
                        child: Text(
                          '${session.user?.displayName ?? ''} · '
                          '${session.branch?.name ?? 'No branch'}',
                        ),
                      ),
                    ),
                  if (session.can(ZxPermission.manageEmployees.code) ||
                      session.can(ZxPermission.manageBranches.code))
                    IconButton(
                      tooltip: 'Employee accounts',
                      onPressed: () =>
                          showEmployeeManagementDialog(context, ref),
                      icon: const Icon(Icons.manage_accounts_outlined),
                    ),
                  IconButton(
                    tooltip: 'Change password',
                    onPressed: _changePassword,
                    icon: const Icon(Icons.key_outlined),
                  ),
                  IconButton(
                    tooltip: 'Set quick PIN',
                    onPressed: _setQuickPin,
                    icon: const Icon(Icons.dialpad_outlined),
                  ),
                  IconButton(
                    tooltip: 'Lock session',
                    onPressed:
                        ref.read(sessionControllerProvider.notifier).lock,
                    icon: const Icon(Icons.lock_outline),
                  ),
                  IconButton(
                    tooltip: 'Switch business',
                    onPressed: ref
                        .read(sessionControllerProvider.notifier)
                        .switchBusiness,
                    icon: const Icon(Icons.swap_horiz),
                  ),
                  const SizedBox(width: 8),
                ],
              ),
              body: Row(
                children: [
                  if (wide) navigation,
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      child: widget.child,
                    ),
                  ),
                ],
              ),
              drawer: wide ? null : Drawer(child: navigation),
            ),
            if (session.isLocked)
              Positioned.fill(
                child: _SessionLockOverlay(
                  onUnlock: _unlock,
                  onSwitchUser: (username, pin) async {
                    final result = await ref
                        .read(sessionControllerProvider.notifier)
                        .switchUserWithPin(username, pin);
                    return result.fold((_) => false, (_) => true);
                  },
                  onLogout: ref.read(sessionControllerProvider.notifier).logout,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _setQuickPin() async {
    final user = ref.read(sessionControllerProvider).user;
    if (user == null) return;
    final currentPassword = TextEditingController();
    final pin = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Set quick PIN'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: currentPassword,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Current password',
                ),
              ),
              TextField(
                controller: pin,
                obscureText: true,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Quick PIN (4 to 8 digits)',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final result = await ref.read(authRepositoryProvider).setQuickPin(
                    userId: user.id,
                    currentPassword: currentPassword.text,
                    pin: pin.text,
                  );
              if (!dialogContext.mounted) return;
              result.fold(
                (failure) => ScaffoldMessenger.of(dialogContext).showSnackBar(
                  SnackBar(content: Text(failure.message)),
                ),
                (_) => Navigator.pop(dialogContext, true),
              );
            },
            child: const Text('Save PIN'),
          ),
        ],
      ),
    );
    currentPassword.dispose();
    pin.dispose();
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Quick PIN saved.')));
    }
  }

  Future<void> _changePassword() async {
    final current = TextEditingController();
    final next = TextEditingController();
    final recovery = TextEditingController();
    final session = ref.read(sessionControllerProvider);
    final user = session.user;
    if (user == null) return;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Change password'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                  controller: current,
                  obscureText: true,
                  decoration:
                      const InputDecoration(labelText: 'Current password')),
              TextField(
                  controller: next,
                  obscureText: true,
                  decoration: const InputDecoration(
                      labelText: 'New password (8+ characters)')),
              TextField(
                  controller: recovery,
                  obscureText: true,
                  decoration: const InputDecoration(
                      labelText: 'New owner recovery code (optional)')),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              final result =
                  await ref.read(authRepositoryProvider).changePassword(
                        userId: user.id,
                        currentPassword: current.text,
                        newPassword: next.text,
                        recoveryCode:
                            recovery.text.trim().isEmpty ? null : recovery.text,
                      );
              if (!dialogContext.mounted) return;
              result.fold(
                (failure) => ScaffoldMessenger.of(dialogContext)
                    .showSnackBar(SnackBar(content: Text(failure.message))),
                (_) => Navigator.pop(dialogContext, true),
              );
            },
            child: const Text('Update password'),
          ),
        ],
      ),
    );
    current.dispose();
    next.dispose();
    recovery.dispose();
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Password updated.')));
    }
  }
}

class _NavDestination {
  const _NavDestination(this.route, this.label, this.icon);
  final String route;
  final String label;
  final IconData icon;
}

class _SessionLockOverlay extends StatefulWidget {
  const _SessionLockOverlay({
    required this.onUnlock,
    required this.onSwitchUser,
    required this.onLogout,
  });
  final Future<bool> Function(String password) onUnlock;
  final Future<bool> Function(String username, String pin) onSwitchUser;
  final Future<void> Function() onLogout;

  @override
  State<_SessionLockOverlay> createState() => _SessionLockOverlayState();
}

class _SessionLockOverlayState extends State<_SessionLockOverlay> {
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || _password.text.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final unlocked = await widget.onUnlock(_password.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = unlocked ? null : 'Incorrect password.';
      if (unlocked) _password.clear();
    });
  }

  Future<void> _switchUser() async {
    final username = TextEditingController();
    final pin = TextEditingController();
    var busy = false;
    String? errorMessage;
    BuildContext? dialogContext;
    StateSetter? updateDialog;

    Future<void> submit() async {
      final activeDialogContext = dialogContext;
      final setDialogState = updateDialog;
      if (busy || activeDialogContext == null || setDialogState == null) return;
      setDialogState(() {
        busy = true;
        errorMessage = null;
      });
      final switched = await widget.onSwitchUser(username.text, pin.text);
      if (!activeDialogContext.mounted) return;
      if (switched) {
        Navigator.pop(activeDialogContext);
      } else {
        setDialogState(() {
          busy = false;
          errorMessage = 'Incorrect username or quick PIN.';
        });
      }
    }

    try {
      await showDialog<void>(
        context: context,
        builder: (context) => StatefulBuilder(
          builder: (activeContext, setDialogState) {
            dialogContext = activeContext;
            updateDialog = setDialogState;
            return AlertDialog(
              title: const Text('Switch user'),
              content: SizedBox(
                width: 360,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: username,
                      autofocus: true,
                      decoration: const InputDecoration(labelText: 'Username'),
                    ),
                    TextField(
                      controller: pin,
                      obscureText: true,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Quick PIN'),
                      onSubmitted: (_) => submit(),
                    ),
                    if (errorMessage != null) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        errorMessage!,
                        style: TextStyle(
                          color: Theme.of(activeContext).colorScheme.error,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: busy ? null : () => Navigator.pop(activeContext),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: busy ? null : submit,
                  child: Text(busy ? 'Switching...' : 'Switch user'),
                ),
              ],
            );
          },
        ),
      );
    } finally {
      username.dispose();
      pin.dispose();
    }
  }

  @override
  Widget build(BuildContext context) => Material(
        color: Theme.of(context).colorScheme.scrim.withOpacity(0.82),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xxl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.lock_outline, size: 42),
                    const SizedBox(height: AppSpacing.md),
                    Text('Session locked',
                        style: Theme.of(context).textTheme.headlineSmall),
                    const SizedBox(height: AppSpacing.sm),
                    const Text('Enter your password to continue.'),
                    const SizedBox(height: AppSpacing.md),
                    TextField(
                      controller: _password,
                      autofocus: true,
                      obscureText: true,
                      decoration: InputDecoration(
                        labelText: 'Password',
                        errorText: _error,
                      ),
                      onSubmitted: (_) => _submit(),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _busy ? null : _submit,
                        child: Text(_busy ? 'Checking...' : 'Unlock'),
                      ),
                    ),
                    TextButton(
                      onPressed: _busy ? null : _switchUser,
                      child: const Text('Switch user with quick PIN'),
                    ),
                    TextButton(
                      onPressed: widget.onLogout,
                      child: const Text('Sign out'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}
