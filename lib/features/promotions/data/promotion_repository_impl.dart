import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/audit/audit_event_writer.dart';
import '../../../core/database/app_database.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/permissions/permission_check.dart';
import '../../../core/permissions/permissions.dart';
import '../../../core/sync/data/sync_outbox_repository_impl.dart';
import '../../../core/sync/data/sync_outbox_writer.dart';
import '../../../core/sync/domain/sync_entities.dart';
import '../../../core/utils/result.dart';
import '../domain/entities/promotion_entities.dart';
import '../domain/repositories/promotion_repository.dart';

class PromotionRepositoryImpl implements PromotionRepository {
  PromotionRepositoryImpl(this._database);

  final AppDatabase _database;
  final Uuid _uuid = const Uuid();

  SyncOutboxWriter get _syncOutbox =>
      SyncOutboxWriter(SyncOutboxRepositoryImpl(_database));

  @override
  Stream<List<Promotion>> watchPromotions(String organizationId) {
    final query = _database.select(_database.promotions)
      ..where(
        (row) =>
            row.organizationId.equals(organizationId) & row.deletedAt.isNull(),
      )
      ..orderBy([
        (row) => OrderingTerm.desc(row.isActive),
        (row) => OrderingTerm.desc(row.priority),
        (row) => OrderingTerm.desc(row.startsAt),
      ]);
    return query.watch().asyncMap((rows) async {
      final result = <Promotion>[];
      for (final row in rows) {
        result.add(await _mapPromotion(row));
      }
      return result;
    });
  }

  Future<Promotion> _mapPromotion(PromotionRow row) async {
    final tiers = await (_database.select(_database.promotionTiers)
          ..where((tier) => tier.promotionId.equals(row.id))
          ..orderBy([(tier) => OrderingTerm.asc(tier.minQty)]))
        .get();
    String? scopeName;
    if (row.scope == PromotionScope.product.code && row.scopeId != null) {
      final product = await (_database.select(_database.products)
            ..where((p) => p.id.equals(row.scopeId!)))
          .getSingleOrNull();
      scopeName = product?.name;
    } else if (row.scope == PromotionScope.category.code &&
        row.scopeId != null) {
      final category = await (_database.select(_database.categories)
            ..where((c) => c.id.equals(row.scopeId!)))
          .getSingleOrNull();
      scopeName = category?.name;
    }
    return Promotion(
      id: row.id,
      name: row.name,
      type: PromotionType.fromCode(row.type),
      scope: PromotionScope.fromCode(row.scope),
      scopeId: row.scopeId,
      scopeName: scopeName,
      startsAt: row.startsAt,
      endsAt: row.endsAt,
      isActive: row.isActive,
      priority: row.priority,
      tiers: [
        for (final tier in tiers)
          PromotionTier(id: tier.id, minQty: tier.minQty, value: tier.value),
      ],
      deletedAt: row.deletedAt,
    );
  }

  @override
  Future<Result<String>> savePromotion({
    required String organizationId,
    required String userId,
    required String deviceId,
    required PromotionDraft draft,
  }) async {
    final name = draft.name.trim();
    if (name.isEmpty) {
      return const FailureResult(
        ValidationFailure('Promotion name is required.'),
      );
    }
    if (!draft.endsAt.isAfter(draft.startsAt)) {
      return const FailureResult(
        ValidationFailure('The promotion end must be after its start.'),
      );
    }
    if (draft.tiers.isEmpty) {
      return const FailureResult(
        ValidationFailure('Add at least one tier to the promotion.'),
      );
    }
    for (final tier in draft.tiers) {
      if (tier.minQty <= 0) {
        return const FailureResult(
          ValidationFailure('Tier minimum quantity must be greater than zero.'),
        );
      }
      if (tier.value <= 0) {
        return const FailureResult(
          ValidationFailure('Tier value must be greater than zero.'),
        );
      }
      if (draft.type == PromotionType.percentageOff && tier.value > 10000) {
        return const FailureResult(
          ValidationFailure('Percentage tiers cannot exceed 100%.'),
        );
      }
    }
    if ((draft.scope == PromotionScope.product ||
            draft.scope == PromotionScope.category) &&
        (draft.scopeId == null || draft.scopeId!.trim().isEmpty)) {
      return const FailureResult(
        ValidationFailure('Choose the product or category for this promotion.'),
      );
    }
    try {
      final id = draft.id ?? _uuid.v4();
      final now = DateTime.now();
      final actor = await _requireManage(organizationId, userId);
      if (!actor) {
        return const FailureResult(
          PermissionFailure('You are not allowed to manage promotions.'),
        );
      }
      final existing = draft.id == null
          ? null
          : await (_database.select(_database.promotions)
                ..where(
                  (row) =>
                      row.id.equals(draft.id!) &
                      row.organizationId.equals(organizationId),
                ))
              .getSingleOrNull();
      if (draft.id != null && existing == null) {
        return const FailureResult(NotFoundFailure('Promotion not found.'));
      }
      final nextVersion = (existing?.version ?? 0) + 1;
      await _database.transaction(() async {
        if (existing == null) {
          await _database.into(_database.promotions).insert(
                PromotionsCompanion.insert(
                  id: id,
                  organizationId: organizationId,
                  name: name,
                  type: draft.type.code,
                  scope: draft.scope.code,
                  scopeId: Value(
                    draft.scope == PromotionScope.all
                        ? null
                        : draft.scopeId?.trim(),
                  ),
                  startsAt: draft.startsAt,
                  endsAt: draft.endsAt,
                  isActive: Value(draft.isActive),
                  priority: Value(draft.priority),
                  createdAt: Value(now),
                  updatedAt: Value(now),
                  version: Value(nextVersion),
                ),
              );
        } else {
          await (_database.update(_database.promotions)
                ..where((row) => row.id.equals(id)))
              .write(
            PromotionsCompanion(
              name: Value(name),
              type: Value(draft.type.code),
              scope: Value(draft.scope.code),
              scopeId: Value(
                draft.scope == PromotionScope.all
                    ? null
                    : draft.scopeId?.trim(),
              ),
              startsAt: Value(draft.startsAt),
              endsAt: Value(draft.endsAt),
              isActive: Value(draft.isActive),
              priority: Value(draft.priority),
              updatedAt: Value(now),
              version: Value(nextVersion),
            ),
          );
          await (_database.delete(_database.promotionTiers)
                ..where((tier) => tier.promotionId.equals(id)))
              .go();
        }
        for (final tier in draft.tiers) {
          await _database.into(_database.promotionTiers).insert(
                PromotionTiersCompanion.insert(
                  id: tier.id ?? _uuid.v4(),
                  promotionId: id,
                  minQty: tier.minQty,
                  value: tier.value,
                  createdAt: Value(now),
                  updatedAt: Value(now),
                ),
              );
        }
        await AuditEventWriter(_database).record(
          organizationId: organizationId,
          branchId: null,
          actorUserId: userId,
          action: existing == null ? 'PROMOTION_CREATED' : 'PROMOTION_UPDATED',
          entityType: 'promotion',
          entityId: id,
          occurredAt: now,
          details: {
            'name': name,
            'type': draft.type.code,
            'scope': draft.scope.code,
            'is_active': draft.isActive,
            'tier_count': draft.tiers.length,
          },
        );
        await _syncOutbox.enqueue(
          organizationId: organizationId,
          entityType: 'promotion',
          entityId: id,
          operation: SyncOperation.upsert,
          payload: {
            'id': id,
            'name': name,
            'type': draft.type.code,
            'scope': draft.scope.code,
            'scope_id': draft.scope == PromotionScope.all
                ? null
                : draft.scopeId?.trim(),
            'starts_at': draft.startsAt.toIso8601String(),
            'ends_at': draft.endsAt.toIso8601String(),
            'is_active': draft.isActive,
            'priority': draft.priority,
            'tiers': [
              for (final tier in draft.tiers)
                {'min_qty': tier.minQty, 'value': tier.value},
            ],
            'updated_at': now.toIso8601String(),
          },
          baseVersion: existing?.version ?? 0,
          localVersion: nextVersion,
          deviceId: deviceId,
          userId: userId,
        );
      });
      return Success(id);
    } catch (error, stack) {
      AppLogger.error('Promotion save failed', error: error, stackTrace: stack);
      return const FailureResult(
        DatabaseFailure('Could not save the promotion.'),
      );
    }
  }

  @override
  Future<Result<void>> setActive({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String promotionId,
    required bool isActive,
  }) =>
      _mutate(
        organizationId: organizationId,
        userId: userId,
        deviceId: deviceId,
        promotionId: promotionId,
        action: isActive ? 'PROMOTION_ACTIVATED' : 'PROMOTION_DEACTIVATED',
        mutation: (row, now, nextVersion) async {
          await (_database.update(_database.promotions)
                ..where((r) => r.id.equals(promotionId)))
              .write(
            PromotionsCompanion(
              isActive: Value(isActive),
              updatedAt: Value(now),
              version: Value(nextVersion),
            ),
          );
          return {'is_active': isActive};
        },
        deleted: false,
      );

  @override
  Future<Result<void>> deletePromotion({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String promotionId,
  }) =>
      _mutate(
        organizationId: organizationId,
        userId: userId,
        deviceId: deviceId,
        promotionId: promotionId,
        action: 'PROMOTION_DELETED',
        mutation: (row, now, nextVersion) async {
          await (_database.update(_database.promotions)
                ..where((r) => r.id.equals(promotionId)))
              .write(
            PromotionsCompanion(
              deletedAt: Value(now),
              updatedAt: Value(now),
              version: Value(nextVersion),
            ),
          );
          return {'deleted': true};
        },
        deleted: true,
      );

  @override
  Future<Result<void>> restorePromotion({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String promotionId,
  }) =>
      _mutate(
        organizationId: organizationId,
        userId: userId,
        deviceId: deviceId,
        promotionId: promotionId,
        action: 'PROMOTION_RESTORED',
        mutation: (row, now, nextVersion) async {
          await (_database.update(_database.promotions)
                ..where((r) => r.id.equals(promotionId)))
              .write(
            PromotionsCompanion(
              deletedAt: const Value(null),
              updatedAt: Value(now),
              version: Value(nextVersion),
            ),
          );
          return {'restored': true};
        },
        includeDeleted: true,
      );

  Future<Result<void>> _mutate({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String promotionId,
    required String action,
    required Future<Map<String, Object?>> Function(
      PromotionRow row,
      DateTime now,
      int nextVersion,
    ) mutation,
    bool deleted = false,
    bool includeDeleted = false,
  }) async {
    try {
      if (!await _requireManage(organizationId, userId)) {
        return const FailureResult(
          PermissionFailure('You are not allowed to manage promotions.'),
        );
      }
      final query = _database.select(_database.promotions)
        ..where(
          (row) =>
              row.id.equals(promotionId) &
              row.organizationId.equals(organizationId),
        );
      final row = await query.getSingleOrNull();
      if (row == null || (!includeDeleted && row.deletedAt != null)) {
        return const FailureResult(NotFoundFailure('Promotion not found.'));
      }
      final now = DateTime.now();
      final nextVersion = row.version + 1;
      final details = await _database.transaction<Map<String, Object?>>(
        () async {
          final details = await mutation(row, now, nextVersion);
          await AuditEventWriter(_database).record(
            organizationId: organizationId,
            branchId: null,
            actorUserId: userId,
            action: action,
            entityType: 'promotion',
            entityId: promotionId,
            occurredAt: now,
            details: details,
          );
          await _syncOutbox.enqueue(
            organizationId: organizationId,
            entityType: 'promotion',
            entityId: promotionId,
            operation: deleted ? SyncOperation.delete : SyncOperation.upsert,
            payload: {
              'id': promotionId,
              'updated_at': now.toIso8601String(),
              ...details,
            },
            baseVersion: row.version,
            localVersion: nextVersion,
            deviceId: deviceId,
            userId: userId,
          );
          return details;
        },
      );
      details;
      return const Success(null);
    } catch (error, stack) {
      AppLogger.error(
        'Promotion mutation failed',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(
        DatabaseFailure('Could not update the promotion.'),
      );
    }
  }

  Future<bool> _requireManage(String organizationId, String userId) =>
      PermissionCheck(_database).has(
        userId: userId,
        organizationId: organizationId,
        permissionCode: ZxPermission.managePromotions.code,
      );
}
