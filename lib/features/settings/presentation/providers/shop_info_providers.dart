import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/utils/result.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../data/shop_info_repository_impl.dart';
import '../../domain/entities/shop_info_entities.dart';
import '../../domain/repositories/shop_info_repository.dart';

final shopInfoRepositoryProvider = Provider<ShopInfoRepository>((ref) {
  return ShopInfoRepositoryImpl(ref.watch(appDatabaseProvider));
});

final shopInfoProvider = StreamProvider<ShopInfo?>((ref) {
  final organizationId = ref.watch(sessionControllerProvider).business?.id;
  if (organizationId == null) return Stream.value(null);
  return ref.watch(shopInfoRepositoryProvider).watchShopInfo(organizationId);
});

class ShopInfoActions {
  ShopInfoActions(this._ref);
  final Ref _ref;

  Future<Result<void>> save(ShopInfoDraft draft) async {
    final values = _sessionValues();
    if (values == null) {
      return const FailureResult(
        PermissionFailure('You are not allowed to manage shop information.'),
      );
    }
    final result = await _ref.read(shopInfoRepositoryProvider).saveShopInfo(
          organizationId: values.$1,
          userId: values.$2,
          draft: draft,
        );
    await result.fold(
      (_) async {},
      (_) async =>
          _ref.read(sessionControllerProvider.notifier).refreshAccess(),
    );
    return result;
  }

  Future<Result<String>> saveLogo(String sourcePath) async {
    final values = _sessionValues();
    if (values == null) {
      return const FailureResult(
        PermissionFailure('You are not allowed to manage shop information.'),
      );
    }
    return _ref.read(shopInfoRepositoryProvider).saveLogo(
          organizationId: values.$1,
          userId: values.$2,
          sourcePath: sourcePath,
        );
  }

  Future<Result<void>> removeLogo() async {
    final values = _sessionValues();
    if (values == null) {
      return const FailureResult(
        PermissionFailure('You are not allowed to manage shop information.'),
      );
    }
    return _ref.read(shopInfoRepositoryProvider).removeLogo(
          organizationId: values.$1,
          userId: values.$2,
        );
  }

  (String, String)? _sessionValues() {
    final session = _ref.read(sessionControllerProvider);
    final organizationId = session.business?.id;
    final userId = session.user?.id;
    if (organizationId == null ||
        userId == null ||
        !session.can(ZxPermission.manageSettings.code)) {
      return null;
    }
    return (organizationId, userId);
  }
}

final shopInfoActionsProvider = Provider(ShopInfoActions.new);
