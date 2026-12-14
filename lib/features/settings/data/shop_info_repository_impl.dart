import 'dart:io';

import 'package:drift/drift.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import '../../../core/database/app_database.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/permissions/permission_check.dart';
import '../../../core/permissions/permissions.dart';
import '../../../core/utils/result.dart';
import '../domain/entities/shop_info_entities.dart';
import '../domain/repositories/shop_info_repository.dart';

class ShopInfoRepositoryImpl implements ShopInfoRepository {
  ShopInfoRepositoryImpl(this._database);

  final AppDatabase _database;
  PermissionCheck get _permissions => PermissionCheck(_database);

  @override
  Stream<ShopInfo?> watchShopInfo(String organizationId) =>
      (_database.select(_database.organizations)
            ..where((row) => row.id.equals(organizationId)))
          .watchSingleOrNull()
          .map((row) => row == null ? null : _map(row));

  @override
  Future<Result<void>> saveShopInfo({
    required String organizationId,
    required String userId,
    required ShopInfoDraft draft,
  }) async {
    if (draft.name.trim().isEmpty) {
      return const FailureResult(
        ValidationFailure('Shop name is required.'),
      );
    }
    if (draft.taxPercentage < 0 || draft.taxPercentage > 100) {
      return const FailureResult(
        ValidationFailure('Tax percentage must be between 0 and 100.'),
      );
    }
    if (draft.discountEnabled &&
        (draft.discountValue < 0 ||
            (draft.discountType == ShopDiscountType.percentage &&
                draft.discountValue > 100))) {
      return const FailureResult(
        ValidationFailure('Discount value is outside the valid range.'),
      );
    }
    try {
      await _requireManageSettings(
        userId: userId,
        organizationId: organizationId,
      );
      await (_database.update(_database.organizations)
            ..where((row) => row.id.equals(organizationId)))
          .write(
        OrganizationsCompanion(
          name: Value(draft.name.trim()),
          shopType: Value(draft.shopType.code),
          currencyCode: Value(draft.currencyCode),
          address: Value(_clean(draft.address)),
          phone: Value(_clean(draft.phone)),
          email: Value(_clean(draft.email)),
          taxPercentageBasisPoints:
              Value((draft.taxPercentage * 10000).round()),
          discountEnabled: Value(draft.discountEnabled),
          discountType: Value(draft.discountType.code),
          discountValue: Value(
            draft.discountType == ShopDiscountType.percentage
                ? (draft.discountValue * 10000).round()
                : draft.discountValue.round(),
          ),
          updatedAt: Value(DateTime.now()),
        ),
      );
      return const Success(null);
    } on _ShopInfoPermissionException catch (error) {
      return FailureResult(PermissionFailure(error.message));
    } catch (error, stack) {
      AppLogger.error(
        'Shop info update failed',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(
        DatabaseFailure('Could not update shop information.'),
      );
    }
  }

  @override
  Future<Result<String>> saveLogo({
    required String organizationId,
    required String userId,
    required String sourcePath,
  }) async {
    try {
      await _requireManageSettings(
        userId: userId,
        organizationId: organizationId,
      );
      final source = File(sourcePath);
      if (!await source.exists()) {
        return const FailureResult(
          ValidationFailure('The selected logo file does not exist.'),
        );
      }
      final directory = await getApplicationSupportDirectory();
      final logoDirectory =
          Directory(path.join(directory.path, 'shop-logos'));
      await logoDirectory.create(recursive: true);
      final extension = path.extension(sourcePath).toLowerCase();
      final destination = File(
        path.join(
          logoDirectory.path,
          '$organizationId${extension.isEmpty ? '.png' : extension}',
        ),
      );
      if (await destination.exists()) await destination.delete();
      await source.copy(destination.path);
      await (_database.update(_database.organizations)
            ..where((row) => row.id.equals(organizationId)))
          .write(OrganizationsCompanion(logoPath: Value(destination.path)));
      return Success(destination.path);
    } on _ShopInfoPermissionException catch (error) {
      return FailureResult(PermissionFailure(error.message));
    } catch (error, stack) {
      AppLogger.error(
        'Shop logo update failed',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(
        DatabaseFailure('Could not update the shop logo.'),
      );
    }
  }

  @override
  Future<Result<void>> removeLogo({
    required String organizationId,
    required String userId,
  }) async {
    try {
      await _requireManageSettings(
        userId: userId,
        organizationId: organizationId,
      );
      final organization = await (_database.select(_database.organizations)
            ..where((row) => row.id.equals(organizationId)))
          .getSingleOrNull();
      if (organization == null) {
        return const FailureResult(NotFoundFailure('Shop not found.'));
      }
      if (organization.logoPath != null) {
        final logo = File(organization.logoPath!);
        if (await logo.exists()) await logo.delete();
      }
      await (_database.update(_database.organizations)
            ..where((row) => row.id.equals(organizationId)))
          .write(const OrganizationsCompanion(logoPath: Value(null)));
      return const Success(null);
    } on _ShopInfoPermissionException catch (error) {
      return FailureResult(PermissionFailure(error.message));
    } catch (error, stack) {
      AppLogger.error(
        'Shop logo removal failed',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(
        DatabaseFailure('Could not remove the shop logo.'),
      );
    }
  }

  Future<void> _requireManageSettings({
    required String userId,
    required String organizationId,
  }) async {
    final allowed = await _permissions.has(
      userId: userId,
      organizationId: organizationId,
      permissionCode: ZxPermission.manageSettings.code,
    );
    if (!allowed) {
      throw const _ShopInfoPermissionException(
        'You do not have permission to manage shop information.',
      );
    }
  }

  ShopInfo _map(OrganizationRow row) => ShopInfo(
        id: row.id,
        name: row.name,
        shopType: ShopType.fromCode(row.shopType),
        currencyCode: row.currencyCode,
        address: row.address,
        phone: row.phone,
        email: row.email,
        taxPercentage: row.taxPercentageBasisPoints / 10000,
        discountEnabled: row.discountEnabled,
        discountType: ShopDiscountType.fromCode(row.discountType),
        discountValue:
            row.discountType == ShopDiscountType.percentage.code
                ? row.discountValue / 10000
                : row.discountValue.toDouble(),
        logoPath: row.logoPath,
      );

  String? _clean(String? value) {
    final clean = value?.trim();
    return clean == null || clean.isEmpty ? null : clean;
  }
}

class _ShopInfoPermissionException implements Exception {
  const _ShopInfoPermissionException(this.message);
  final String message;
}
