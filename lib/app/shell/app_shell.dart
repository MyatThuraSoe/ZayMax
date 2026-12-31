import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../core/database/app_database.dart';
import '../../core/permissions/permissions.dart';
import '../../features/authentication/presentation/providers/auth_providers.dart';
import '../../features/branches/presentation/pages/employee_management_dialog.dart';
import '../../features/sales/presentation/providers/sales_providers.dart';
import '../../features/settings/presentation/providers/organization_settings_providers.dart';
import '../../features/shifts/presentation/providers/shift_providers.dart';
import '../../l10n/app_localizations.dart';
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
  bool _showMenuLabels = true;
  Timer? _idleTimer;
  Timer? _shiftWarningTimer;
  String? _scheduledShiftId;
  final Set<String> _warnedShiftIds = {};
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
    _shiftWarningTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Duration _idleTimeoutFromSettings() {
    final settings = ref.read(organizationSettingsProvider).value;
    final minutes = settings?.idleLockMinutes ?? 0;
    if (minutes <= 0) {
      return Duration.zero;
    }
    return Duration(minutes: minutes);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final timeout = _idleTimeoutFromSettings();
      if (timeout.inSeconds > 0 &&
          DateTime.now().difference(_lastActivity) >= timeout) {
        _lockForIdle();
      } else {
        _resetIdleTimer();
      }
    }
  }

  void _resetIdleTimer() {
    final timeout = _idleTimeoutFromSettings();
    _lastActivity = DateTime.now();
    _idleTimer?.cancel();
    if (timeout.inSeconds > 0) {
      _idleTimer = Timer(timeout, () {
        _lockForIdle();
      });
    }
  }

  void _lockForIdle() {
    // Hold the current cart on the POS page before locking, so nothing is lost.
    if (widget.currentLocation == '/pos') {
      ref.read(posCartProvider.notifier).holdCurrent(label: 'Idle auto-lock');
    }
    ref.read(sessionControllerProvider.notifier).lock();
  }

  Future<bool> _unlock(String password) =>
      ref.read(sessionControllerProvider.notifier).reauthenticate(password);

  void _scheduleShiftWarning(CashShiftRow? shift) {
    if (_scheduledShiftId == shift?.id) return;
    _shiftWarningTimer?.cancel();
    _scheduledShiftId = shift?.id;
    if (shift == null || _warnedShiftIds.contains(shift.id)) return;
    final remaining =
        const Duration(hours: 12) - DateTime.now().difference(shift.openedAt);
    void warn() {
      if (!mounted || !_warnedShiftIds.add(shift.id)) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.shiftOpenWarning),
        ),
      );
    }

    if (remaining <= Duration.zero) {
      WidgetsBinding.instance.addPostFrameCallback((_) => warn());
    } else {
      _shiftWarningTimer = Timer(remaining, warn);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionControllerProvider);
    final shift = ref.watch(openShiftProvider).value;
    _scheduleShiftWarning(shift);
    final l10n = AppLocalizations.of(context)!;
    final wide =
        MediaQuery.sizeOf(context).width >= AppConstants.desktopBreakpoint;
    final items = <_NavDestination>[
      _NavDestination(
        '/dashboard',
        l10n.navDashboard,
        Icons.dashboard_outlined,
        AppColors.dashboard,
      ),
      if (session.can(ZxPermission.processSales.code))
        _NavDestination(
          '/pos',
          l10n.navPos,
          Icons.point_of_sale_outlined,
          AppColors.sales,
        ),
      if (session.can(ZxPermission.processSales.code) ||
          session.can(ZxPermission.viewReports.code) ||
          session.can(ZxPermission.refundTransactions.code))
        _NavDestination(
          '/sales',
          l10n.navSales,
          Icons.receipt_long_outlined,
          AppColors.sales,
        ),
      if (session.can(ZxPermission.processSales.code) ||
          session.can(ZxPermission.manageShifts.code))
        _NavDestination(
          '/shift',
          l10n.navCashShift,
          Icons.point_of_sale_outlined,
          AppColors.sales,
        ),
      if (session.can(ZxPermission.manageOrders.code))
        _NavDestination(
          '/orders',
          l10n.navOrders,
          Icons.shopping_bag_outlined,
          AppColors.orders,
        ),
      if (session.can(ZxPermission.manageDeliveries.code))
        _NavDestination(
          '/deliveries',
          l10n.navDeliveries,
          Icons.delivery_dining_outlined,
          AppColors.deliveries,
        ),
      if (session.can(ZxPermission.viewCustomers.code))
        _NavDestination(
          '/customers',
          l10n.navCustomers,
          Icons.people_outline,
          AppColors.customers,
        ),
      if (session.can(ZxPermission.managePurchases.code))
        _NavDestination(
          '/purchases/suppliers',
          l10n.suppliers,
          Icons.people_alt_outlined,
          AppColors.purchases,
        ),
      if (session.can(ZxPermission.managePurchases.code))
        _NavDestination(
          '/purchases',
          l10n.navPurchases,
          Icons.local_shipping_outlined,
          AppColors.purchases,
        ),
      if (session.can(ZxPermission.viewProducts.code))
        _NavDestination(
          '/products',
          l10n.navProducts,
          Icons.inventory_2_outlined,
          AppColors.products,
        ),
      if (session.can(ZxPermission.viewInventory.code))
        _NavDestination(
          '/inventory',
          l10n.navInventory,
          Icons.warehouse_outlined,
          AppColors.inventory,
        ),
      if (session.can(ZxPermission.managePromotions.code))
        _NavDestination(
          '/promotions',
          l10n.navPromotions,
          Icons.local_offer_outlined,
          AppColors.products,
        ),
      if (session.can(ZxPermission.managePriceLists.code))
        _NavDestination(
          '/price-lists',
          l10n.navPriceLists,
          Icons.sell_outlined,
          AppColors.products,
        ),
      if (session.can(ZxPermission.manageStockCounts.code))
        _NavDestination(
          '/stock-counts',
          l10n.navStockCounts,
          Icons.fact_check_outlined,
          AppColors.inventory,
        ),
      if (session.can(ZxPermission.manageExpenses.code))
        _NavDestination(
          '/expenses',
          l10n.navExpenses,
          Icons.payments_outlined,
          AppColors.expenses,
        ),
      if (session.can(ZxPermission.viewReports.code) ||
          session.can(ZxPermission.viewAccounting.code))
        _NavDestination(
          '/reports',
          l10n.navReports,
          Icons.bar_chart_outlined,
          AppColors.reports,
        ),
      if (session.can(ZxPermission.viewAccounting.code))
        _NavDestination(
          '/accounting',
          l10n.navAccounting,
          Icons.account_balance_outlined,
          AppColors.accounting,
        ),
      if (session.can(ZxPermission.manageBranches.code))
        _NavDestination(
          '/settings/branches',
          l10n.navBranches,
          Icons.store_mall_directory_outlined,
          AppColors.branches,
        ),
      if (session.can(ZxPermission.manageSettings.code))
        _NavDestination(
          '/settings/system',
          l10n.navSystemSettings,
          Icons.tune_outlined,
          AppColors.settings,
        ),
      if (session.can(ZxPermission.viewAuditLogs.code))
        _NavDestination(
          '/settings/audit-logs',
          l10n.navAuditLogs,
          Icons.history_outlined,
          AppColors.settings,
        ),
      if (session.can(ZxPermission.manageSettings.code))
        _NavDestination(
          '/settings/shop-info',
          l10n.navShopInfo,
          Icons.storefront_outlined,
          AppColors.products,
        ),
      if (session.can(ZxPermission.manageSettings.code))
        _NavDestination(
          '/settings/maintenance',
          l10n.navMaintenance,
          Icons.settings_outlined,
          AppColors.settings,
        ),
      _NavDestination(
        '/settings/app-info',
        l10n.navAppInfo,
        Icons.info_outline,
        AppColors.information,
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
                        leading: Container(
                          width: 40,
                          height: 40,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: (index == selected
                                    ? Theme.of(context).colorScheme.primary
                                    : items[index].color)
                                .withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            items[index].icon,
                            color: index == selected
                                ? Theme.of(context).colorScheme.primary
                                : items[index].color,
                          ),
                        ),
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
              message: _showMenuLabels
                  ? l10n.hideMenuLabelsTooltip
                  : l10n.showMenuLabelsTooltip,
              child: ListTile(
                leading: Icon(
                  _showMenuLabels ? Icons.chevron_left : Icons.chevron_right,
                ),
                title: _showMenuLabels ? Text(l10n.hideMenuLabels) : null,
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
                  if (shift != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Chip(
                        avatar: const Icon(
                          Icons.circle,
                          size: 10,
                          color: Colors.green,
                        ),
                        label: Text(
                          l10n.shiftOpenChip(_shiftElapsed(shift.openedAt)),
                        ),
                      ),
                    ),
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
                          '${session.branch?.name ?? l10n.noBranch}',
                        ),
                      ),
                    ),
                  if (session.can(ZxPermission.manageEmployees.code) ||
                      session.can(ZxPermission.manageBranches.code))
                    IconButton(
                      tooltip: l10n.employeeAccounts,
                      onPressed: () =>
                          showEmployeeManagementDialog(context, ref),
                      icon: const Icon(Icons.manage_accounts_outlined),
                    ),
                  IconButton(
                    tooltip: l10n.changePassword,
                    onPressed: _changePassword,
                    icon: const Icon(Icons.key_outlined),
                  ),
                  IconButton(
                    tooltip: l10n.setQuickPin,
                    onPressed: _setQuickPin,
                    icon: const Icon(Icons.dialpad_outlined),
                  ),
                  IconButton(
                    tooltip: l10n.lockSession,
                    onPressed:
                        ref.read(sessionControllerProvider.notifier).lock,
                    icon: const Icon(Icons.lock_outline),
                  ),
                  IconButton(
                    tooltip: l10n.switchBusiness,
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
    final l10n = AppLocalizations.of(context)!;
    final user = ref.read(sessionControllerProvider).user;
    if (user == null) return;
    final currentPassword = TextEditingController();
    final pin = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.setQuickPin),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: currentPassword,
                obscureText: true,
                decoration: InputDecoration(labelText: l10n.currentPassword),
              ),
              TextField(
                controller: pin,
                obscureText: true,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: l10n.quickPinInputHint),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.cancel),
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
            child: Text(l10n.savePin),
          ),
        ],
      ),
    );
    currentPassword.dispose();
    pin.dispose();
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.quickPinSaved)));
    }
  }

  Future<void> _changePassword() async {
    final l10n = AppLocalizations.of(context)!;
    final current = TextEditingController();
    final next = TextEditingController();
    final recovery = TextEditingController();
    final session = ref.read(sessionControllerProvider);
    final user = session.user;
    if (user == null) return;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.changePasswordTitle),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: current,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: l10n.currentPassword,
                ),
              ),
              TextField(
                controller: next,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: l10n.newPasswordHint,
                ),
              ),
              TextField(
                controller: recovery,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: l10n.recoveryCodeHint,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.cancel),
          ),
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
            child: Text(l10n.updatePassword),
          ),
        ],
      ),
    );
    current.dispose();
    next.dispose();
    recovery.dispose();
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.passwordUpdated)));
    }
  }
}

String _shiftElapsed(DateTime openedAt) {
  final elapsed = DateTime.now().difference(openedAt);
  return '${elapsed.inHours.toString().padLeft(2, '0')}:'
      '${elapsed.inMinutes.remainder(60).toString().padLeft(2, '0')}';
}

class _NavDestination {
  const _NavDestination(this.route, this.label, this.icon, this.color);
  final String route;
  final String label;
  final IconData icon;
  final Color color;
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
    final l10n = AppLocalizations.of(context)!;
    if (_busy || _password.text.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final unlocked = await widget.onUnlock(_password.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = unlocked ? null : l10n.incorrectPassword;
      if (unlocked) _password.clear();
    });
  }

  Future<void> _switchUser() async {
    final l10n = AppLocalizations.of(context)!;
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
          errorMessage = l10n.incorrectUsernameOrPin;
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
              title: Text(l10n.switchUserTitle),
              content: SizedBox(
                width: 360,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: username,
                      autofocus: true,
                      decoration: InputDecoration(labelText: l10n.username),
                    ),
                    TextField(
                      controller: pin,
                      obscureText: true,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(labelText: l10n.quickPin),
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
                  child: Text(l10n.cancel),
                ),
                FilledButton(
                  onPressed: busy ? null : submit,
                  child: Text(busy ? l10n.switching : l10n.switchUser),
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
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Material(
      color: Theme.of(context).colorScheme.scrim.withValues(alpha: 0.82),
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
                  Text(
                    l10n.sessionLocked,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(l10n.enterPasswordToContinue),
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    controller: _password,
                    autofocus: true,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: l10n.password,
                      errorText: _error,
                    ),
                    onSubmitted: (_) => _submit(),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _busy ? null : _submit,
                      child: Text(_busy ? l10n.checking : l10n.unlock),
                    ),
                  ),
                  TextButton(
                    onPressed: _busy ? null : _switchUser,
                    child: Text(l10n.switchUserWithQuickPin),
                  ),
                  TextButton(
                    onPressed: widget.onLogout,
                    child: Text(l10n.signOut),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
