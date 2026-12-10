import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/app_failure.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/security/password_hasher.dart';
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
    this.permissions = const {},
    this.message,
  });

  const SessionState.loading() : this(status: SessionStatus.loading);

  final SessionStatus status;
  final AppUser? user;
  final BusinessSummary? business;
  final BranchSummary? branch;
  final Set<String> permissions;
  final String? message;

  bool can(String permission) => permissions.contains(permission);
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
    if (await database.getSetting(AppConstants.deviceId) == null) {
      await database.setSetting(AppConstants.deviceId, const Uuid().v4());
    }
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
    await selectBusiness(business);
  }

  Future<void> selectBusiness(BusinessSummary business) async {
    final user = state.user ??
        await _repository.userById(
          (await ref
              .read(appDatabaseProvider)
              .getSetting(AppConstants.activeUserId))!,
        );
    if (user == null) {
      state = const SessionState(status: SessionStatus.unauthenticated);
      return;
    }
    final branch = await _repository.mainBranch(business.id);
    final permissions = await _repository.permissionsFor(user.id, business.id);
    final database = ref.read(appDatabaseProvider);
    await database.setSetting(AppConstants.activeOrganizationId, business.id);
    if (branch != null) {
      await database.setSetting(AppConstants.activeBranchId, branch.id);
    }
    state = SessionState(
      status: SessionStatus.authenticated,
      user: user,
      business: business,
      branch: branch,
      permissions: permissions,
    );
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
        : const PermissionFailure('You do not have permission for this action.');
  }
}
