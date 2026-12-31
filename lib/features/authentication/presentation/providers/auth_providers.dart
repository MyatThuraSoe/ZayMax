import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/app_failure.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/security/password_hasher.dart';
import '../../../../core/sync/providers/sync_providers.dart';
import '../../../../core/utils/result.dart';
import '../../data/auth_repository_impl.dart';
import '../../domain/entities/session_entities.dart';
import '../../domain/repositories/auth_repository.dart';

final passwordHasherProvider = Provider((ref) => PasswordHasher());

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepositoryImpl(
    ref.watch(appDatabaseProvider),
    ref.watch(passwordHasherProvider),
  );
});

final currentMembershipIsOwnerProvider = FutureProvider<bool>((ref) async {
  final session = ref.watch(sessionControllerProvider);
  final organizationId = session.business?.id;
  final userId = session.user?.id;
  if (organizationId == null || userId == null) return false;
  final database = ref.watch(appDatabaseProvider);
  final membership = await (database.select(database.memberships)
        ..where(
          (row) =>
              row.organizationId.equals(organizationId) &
              row.userId.equals(userId) &
              row.status.equals('active') &
              row.isOwner.equals(true) &
              row.deletedAt.isNull(),
        ))
      .getSingleOrNull();
  return membership != null;
});

enum SessionStatus {
  loading,
  ownerSetupRequired,
  unauthenticated,
  businessSelectionRequired,
  authenticated,
}

@immutable
class SessionState {
  const SessionState({
    required this.status,
    this.user,
    this.business,
    this.branch,
    this.allowedBranches = const [],
    this.permissions = const {},
    this.message,
    this.isLocked = false,
  });

  const SessionState.loading() : this(status: SessionStatus.loading);

  final SessionStatus status;
  final AppUser? user;
  final BusinessSummary? business;

  /// The branch the user is currently working in.
  final BranchSummary? branch;

  /// Every branch the user is authorised to use in the active business.
  /// Owners and manage_branches holders get all active branches; other
  /// employees get only the branches linked through member_branches.
  final List<BranchSummary> allowedBranches;

  final Set<String> permissions;
  final String? message;
  final bool isLocked;

  bool can(String permission) => permissions.contains(permission);

  bool canAccessBranch(String branchId) =>
      allowedBranches.any((candidate) => candidate.id == branchId);

  Set<String> get allowedBranchIds =>
      allowedBranches.map((candidate) => candidate.id).toSet();

  SessionState copyWith({
    SessionStatus? status,
    AppUser? user,
    BusinessSummary? business,
    BranchSummary? branch,
    List<BranchSummary>? allowedBranches,
    Set<String>? permissions,
    String? message,
    bool? isLocked,
  }) =>
      SessionState(
        status: status ?? this.status,
        user: user ?? this.user,
        business: business ?? this.business,
        branch: branch ?? this.branch,
        allowedBranches: allowedBranches ?? this.allowedBranches,
        permissions: permissions ?? this.permissions,
        message: message ?? this.message,
        isLocked: isLocked ?? this.isLocked,
      );
}

final sessionControllerProvider =
    NotifierProvider<SessionController, SessionState>(SessionController.new);

class SessionController extends Notifier<SessionState> {
  AuthRepository get _repository => ref.read(authRepositoryProvider);

  @override
  SessionState build() {
    Future.microtask(_restore);
    return const SessionState.loading();
  }

  Future<void> _restore() async {
    final database = ref.read(appDatabaseProvider);
    await ref.read(deviceIdentityProvider).getOrCreate();
    if (await _repository.userCount() == 0) {
      state = const SessionState(status: SessionStatus.ownerSetupRequired);
      return;
    }
    final userId = await database.getSetting(AppConstants.activeUserId);
    final user = userId == null ? null : await _repository.userById(userId);
    if (user == null) {
      state = const SessionState(status: SessionStatus.unauthenticated);
      return;
    }
    final organizationId =
        await database.getSetting(AppConstants.activeOrganizationId);
    await _finishSignIn(user, preferredOrganizationId: organizationId);
    if (state.status == SessionStatus.authenticated ||
        state.status == SessionStatus.businessSelectionRequired) {
      state = state.copyWith(isLocked: true);
    }
  }

  Future<Result<AppUser>> registerOwner(OwnerRegistration registration) async {
    final result = await _repository.registerOwner(registration);
    await result.fold(
      (_) async {},
      (user) async => _finishSignIn(user),
    );
    return result;
  }

  Future<Result<AppUser>> login(String username, String password) async {
    final result = await _repository.authenticate(username, password);
    await result.fold(
      (_) async {},
      (user) async => _finishSignIn(user),
    );
    return result;
  }

  Future<Result<AppUser>> switchUserWithPin(
    String username,
    String pin,
  ) async {
    final result = await _repository.authenticateWithPin(username, pin);
    await result.fold(
      (_) async {},
      (user) async {
        state = const SessionState.loading();
        await _finishSignIn(user);
      },
    );
    return result;
  }

  Future<void> _finishSignIn(
    AppUser user, {
    String? preferredOrganizationId,
  }) async {
    final database = ref.read(appDatabaseProvider);
    await database.setSetting(AppConstants.activeUserId, user.id);
    final businesses = await _repository.businessesFor(user.id);
    if (businesses.isEmpty) {
      state = SessionState(
        status: SessionStatus.businessSelectionRequired,
        user: user,
        message: 'This account has no active business membership.',
      );
      return;
    }
    BusinessSummary? business;
    if (preferredOrganizationId != null) {
      for (final candidate in businesses) {
        if (candidate.id == preferredOrganizationId) business = candidate;
      }
    }
    business ??= businesses.length == 1 ? businesses.first : null;
    if (business == null) {
      state = SessionState(
        status: SessionStatus.businessSelectionRequired,
        user: user,
      );
      return;
    }
    await selectBusiness(business, user: user);
  }

  Future<void> selectBusiness(
    BusinessSummary business, {
    AppUser? user,
  }) async {
    final database = ref.read(appDatabaseProvider);
    final resolvedUser = user ??
        state.user ??
        await _repository.userById(
          (await database.getSetting(AppConstants.activeUserId))!,
        );
    if (resolvedUser == null) {
      state = const SessionState(status: SessionStatus.unauthenticated);
      return;
    }

    final permissions =
        await _repository.permissionsFor(resolvedUser.id, business.id);
    final allowedBranches =
        await _repository.branchesFor(resolvedUser.id, business.id);

    // Restore the previously active branch only if it is still allowed.
    // Otherwise fall back to the main branch if allowed, then the first
    // allowed branch. A user with no allowed branch gets no branch and
    // every branch-scoped action is refused.
    final savedBranchId =
        await database.getSetting(AppConstants.activeBranchId);
    BranchSummary? branch;
    for (final candidate in allowedBranches) {
      if (candidate.id == savedBranchId) branch = candidate;
    }
    branch ??=
        allowedBranches.where((candidate) => candidate.isMain).firstOrNull;
    branch ??= allowedBranches.firstOrNull;

    await database.setSetting(AppConstants.activeOrganizationId, business.id);
    if (branch != null) {
      await database.setSetting(AppConstants.activeBranchId, branch.id);
    } else {
      await database.deleteSetting(AppConstants.activeBranchId);
    }

    state = SessionState(
      status: SessionStatus.authenticated,
      user: resolvedUser,
      business: business,
      branch: branch,
      allowedBranches: allowedBranches,
      permissions: permissions,
      isLocked: state.isLocked,
      message: allowedBranches.isEmpty
          ? 'You are not assigned to any branch. Ask the owner to assign one.'
          : null,
    );
  }

  /// Switch the working branch. Only branches in [SessionState.allowedBranches]
  /// are accepted; anything else is ignored and reported as a failure.
  Future<PermissionFailure?> selectBranch(String branchId) async {
    BranchSummary? target;
    for (final candidate in state.allowedBranches) {
      if (candidate.id == branchId) target = candidate;
    }
    if (target == null) {
      return const PermissionFailure('You are not assigned to that branch.');
    }
    await ref
        .read(appDatabaseProvider)
        .setSetting(AppConstants.activeBranchId, target.id);
    state = state.copyWith(branch: target);
    return null;
  }

  /// Re-read branches and permissions for the active business. Call after
  /// creating a branch or changing an assignment so the session reflects it.
  Future<void> refreshAccess() async {
    final business = state.business;
    if (business == null || state.status != SessionStatus.authenticated) return;
    await selectBusiness(business, user: state.user);
  }

  Future<List<BusinessSummary>> availableBusinesses() async {
    final userId = state.user?.id;
    return userId == null ? [] : _repository.businessesFor(userId);
  }

  Future<void> switchBusiness() async {
    final database = ref.read(appDatabaseProvider);
    await database.deleteSetting(AppConstants.activeOrganizationId);
    await database.deleteSetting(AppConstants.activeBranchId);
    state = SessionState(
      status: SessionStatus.businessSelectionRequired,
      user: state.user,
    );
  }

  void lock() {
    if (state.status == SessionStatus.authenticated && !state.isLocked) {
      state = state.copyWith(isLocked: true);
    }
  }

  Future<bool> reauthenticate(String password) async {
    final user = state.user;
    if (!state.isLocked || user == null) return false;
    final result = await _repository.authenticate(user.username, password);
    if (result is Success<AppUser> && result.value.id == user.id) {
      state = state.copyWith(isLocked: false);
      return true;
    }
    return false;
  }

  Future<void> logout() async {
    final database = ref.read(appDatabaseProvider);
    await database.deleteSetting(AppConstants.activeUserId);
    await database.deleteSetting(AppConstants.activeOrganizationId);
    await database.deleteSetting(AppConstants.activeBranchId);
    state = const SessionState(status: SessionStatus.unauthenticated);
  }

  PermissionFailure? requirePermission(String permission) {
    return state.can(permission)
        ? null
        : const PermissionFailure(
            'You do not have permission for this action.',
          );
  }

  /// Application-layer branch guard used by feature Actions before calling
  /// a repository. The repository performs the same check against the
  /// database, so this is a fast fail, not the only line of defence.
  PermissionFailure? requireBranch(String? branchId) {
    if (branchId == null) {
      return const PermissionFailure('Select a branch first.');
    }
    return state.canAccessBranch(branchId)
        ? null
        : const PermissionFailure('You are not assigned to that branch.');
  }
}
