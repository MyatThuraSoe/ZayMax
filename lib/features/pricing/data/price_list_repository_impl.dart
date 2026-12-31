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
import '../domain/entities/price_list_entities.dart';
import '../domain/repositories/price_list_repository.dart';

class PriceListRepositoryImpl implements PriceListRepository {
  PriceListRepositoryImpl(this._database);

  final AppDatabase _database;
  final Uuid _uuid = const Uuid();

  SyncOutboxWriter get _syncOutbox =>
      SyncOutboxWriter(SyncOutboxRepositoryImpl(_database));

  @override
  Stream<List<PriceListSummary>> watchPriceLists(String organizationId) {
    final query = _database.select(_database.priceLists)
      ..where(
        (row) =>
            row.organizationId.equals(organizationId) & row.deletedAt.isNull(),
      )
      ..orderBy([
        (row) => OrderingTerm.desc(row.isActive),
        (row) => OrderingTerm.asc(row.name),
      ]);
    return query.watch().asyncMap((rows) async {
      final result = <PriceListSummary>[];
      for (final row in rows) {
        final count = await (_database.selectOnly(_database.priceListItems)
              ..addColumns([_database.priceListItems.id.count()])
              ..where(_database.priceListItems.priceListId.equals(row.id)))
            .map((r) => r.read(_database.priceListItems.id.count()) ?? 0)
            .getSingle();
        result.add(
          PriceListSummary(
            id: row.id,
            name: row.name,
            isActive: row.isActive,
            itemCount: count,
            updatedAt: row.updatedAt,
          ),
        );
      }
      return result;
    });
  }

  @override
  Stream<Map<String, int>> watchPriceListPrices({
    required String organizationId,
    required String priceListId,
  }) {
    final query = _database.select(_database.priceListItems)
      ..where(
        (row) =>
            row.organizationId.equals(organizationId) &
            row.priceListId.equals(priceListId),
      );
    return query.watch().map(
          (rows) => {for (final row in rows) row.variantId: row.priceMinor},
        );
  }

  @override
  Future<PriceListDetail?> priceListDetail({
    required String organizationId,
    required String priceListId,
  }) async {
    final row = await (_database.select(_database.priceLists)
          ..where(
            (r) =>
                r.id.equals(priceListId) &
                r.organizationId.equals(organizationId) &
                r.deletedAt.isNull(),
          ))
        .getSingleOrNull();
    if (row == null) return null;
    final itemsQuery = _database.select(_database.priceListItems).join([
      innerJoin(
        _database.productVariants,
        _database.productVariants.id
            .equalsExp(_database.priceListItems.variantId),
      ),
      innerJoin(
        _database.products,
        _database.products.id.equalsExp(_database.productVariants.productId),
      ),
    ])
      ..where(_database.priceListItems.priceListId.equals(row.id))
      ..orderBy([OrderingTerm.asc(_database.products.name)]);
    final itemRows = await itemsQuery.get();
    return PriceListDetail(
      id: row.id,
      name: row.name,
      isActive: row.isActive,
      items: [
        for (final result in itemRows)
          PriceListItemDetail(
            variantId: result.readTable(_database.priceListItems).variantId,
            productName: result.readTable(_database.products).name,
            variantName: result.readTable(_database.productVariants).name,
            sku: result.readTable(_database.productVariants).sku,
            priceMinor: result.readTable(_database.priceListItems).priceMinor,
            basePriceMinor:
                result.readTable(_database.productVariants).sellingPriceMinor,
          ),
      ],
    );
  }

  @override
  Future<PriceListDetail?> activePriceList(String organizationId) async {
    final row = await (_database.select(_database.priceLists)
          ..where(
            (r) =>
                r.organizationId.equals(organizationId) &
                r.isActive.equals(true) &
                r.deletedAt.isNull(),
          )
          ..limit(1))
        .getSingleOrNull();
    if (row == null) return null;
    return priceListDetail(organizationId: organizationId, priceListId: row.id);
  }

  @override
  Future<Result<String>> savePriceList({
    required String organizationId,
    required String userId,
    required String deviceId,
    required PriceListDraft draft,
  }) async {
    final name = draft.name.trim();
    if (name.isEmpty) {
      return const FailureResult(
        ValidationFailure('Price list name is required.'),
      );
    }
    final seen = <String>{};
    for (final item in draft.items) {
      if (item.variantId.trim().isEmpty) {
        return const FailureResult(
          ValidationFailure('Choose a product variant for every price row.'),
        );
      }
      if (item.priceMinor < 0) {
        return const FailureResult(
          ValidationFailure('Prices cannot be negative.'),
        );
      }
      if (!seen.add(item.variantId)) {
        return const FailureResult(
          ValidationFailure('A variant can appear only once in a price list.'),
        );
      }
    }
    try {
      if (!await _requireManage(organizationId, userId)) {
        return const FailureResult(
          PermissionFailure('You are not allowed to manage price lists.'),
        );
      }
      final id = draft.id ?? _uuid.v4();
      final now = DateTime.now();
      final existing = draft.id == null
          ? null
          : await (_database.select(_database.priceLists)
                ..where(
                  (r) =>
                      r.id.equals(draft.id!) &
                      r.organizationId.equals(organizationId),
                ))
              .getSingleOrNull();
      if (draft.id != null && existing == null) {
        return const FailureResult(NotFoundFailure('Price list not found.'));
      }
      final nextVersion = (existing?.version ?? 0) + 1;
      await _database.transaction(() async {
        if (draft.isActive) {
          final others = await (_database.select(_database.priceLists)
                ..where(
                  (r) =>
                      r.organizationId.equals(organizationId) &
                      r.id.equals(id).not() &
                      r.isActive.equals(true),
                ))
              .get();
          for (final other in others) {
            await (_database.update(_database.priceLists)
                  ..where((r) => r.id.equals(other.id)))
                .write(
              PriceListsCompanion(
                isActive: const Value(false),
                updatedAt: Value(now),
                version: Value(other.version + 1),
              ),
            );
          }
        }
        if (existing == null) {
          await _database.into(_database.priceLists).insert(
                PriceListsCompanion.insert(
                  id: id,
                  organizationId: organizationId,
                  name: name,
                  isActive: Value(draft.isActive),
                  createdAt: Value(now),
                  updatedAt: Value(now),
                  version: Value(nextVersion),
                ),
              );
        } else {
          await (_database.update(_database.priceLists)
                ..where((r) => r.id.equals(id)))
              .write(
            PriceListsCompanion(
              name: Value(name),
              isActive: Value(draft.isActive),
              updatedAt: Value(now),
              version: Value(nextVersion),
            ),
          );
          await (_database.delete(_database.priceListItems)
                ..where((r) => r.priceListId.equals(id)))
              .go();
        }
        for (final item in draft.items) {
          await _database.into(_database.priceListItems).insert(
                PriceListItemsCompanion.insert(
                  id: _uuid.v4(),
                  organizationId: organizationId,
                  priceListId: id,
                  variantId: item.variantId,
                  priceMinor: item.priceMinor,
                  createdAt: Value(now),
                  updatedAt: Value(now),
                ),
              );
        }
        await AuditEventWriter(_database).record(
          organizationId: organizationId,
          branchId: null,
          actorUserId: userId,
          action:
              existing == null ? 'PRICE_LIST_CREATED' : 'PRICE_LIST_UPDATED',
          entityType: 'price_list',
          entityId: id,
          occurredAt: now,
          details: {
            'name': name,
            'is_active': draft.isActive,
            'item_count': draft.items.length,
          },
        );
        await _syncOutbox.enqueue(
          organizationId: organizationId,
          entityType: 'price_list',
          entityId: id,
          operation: SyncOperation.upsert,
          payload: {
            'id': id,
            'name': name,
            'is_active': draft.isActive,
            'items': [
              for (final item in draft.items)
                {'variant_id': item.variantId, 'price_minor': item.priceMinor},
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
      AppLogger.error(
        'Price list save failed',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(
        DatabaseFailure('Could not save the price list.'),
      );
    }
  }

  @override
  Future<Result<void>> setActive({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String priceListId,
    required bool isActive,
  }) async {
    try {
      if (!await _requireManage(organizationId, userId)) {
        return const FailureResult(
          PermissionFailure('You are not allowed to manage price lists.'),
        );
      }
      final row = await (_database.select(_database.priceLists)
            ..where(
              (r) =>
                  r.id.equals(priceListId) &
                  r.organizationId.equals(organizationId) &
                  r.deletedAt.isNull(),
            ))
          .getSingleOrNull();
      if (row == null) {
        return const FailureResult(NotFoundFailure('Price list not found.'));
      }
      final now = DateTime.now();
      await _database.transaction(() async {
        if (isActive) {
          final others = await (_database.select(_database.priceLists)
                ..where(
                  (r) =>
                      r.organizationId.equals(organizationId) &
                      r.id.equals(priceListId).not() &
                      r.isActive.equals(true),
                ))
              .get();
          for (final other in others) {
            await (_database.update(_database.priceLists)
                  ..where((r) => r.id.equals(other.id)))
                .write(
              PriceListsCompanion(
                isActive: const Value(false),
                updatedAt: Value(now),
                version: Value(other.version + 1),
              ),
            );
          }
        }
        await (_database.update(_database.priceLists)
              ..where((r) => r.id.equals(priceListId)))
            .write(
          PriceListsCompanion(
            isActive: Value(isActive),
            updatedAt: Value(now),
            version: Value(row.version + 1),
          ),
        );
        await AuditEventWriter(_database).record(
          organizationId: organizationId,
          branchId: null,
          actorUserId: userId,
          action: isActive ? 'PRICE_LIST_ACTIVATED' : 'PRICE_LIST_DEACTIVATED',
          entityType: 'price_list',
          entityId: priceListId,
          occurredAt: now,
          details: {'is_active': isActive},
        );
        await _syncOutbox.enqueue(
          organizationId: organizationId,
          entityType: 'price_list',
          entityId: priceListId,
          operation: SyncOperation.upsert,
          payload: {
            'id': priceListId,
            'is_active': isActive,
            'updated_at': now.toIso8601String(),
          },
          baseVersion: row.version,
          localVersion: row.version + 1,
          deviceId: deviceId,
          userId: userId,
        );
      });
      return const Success(null);
    } catch (error, stack) {
      AppLogger.error(
        'Price list activation failed',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(
        DatabaseFailure('Could not update the price list.'),
      );
    }
  }

  @override
  Future<Result<void>> deletePriceList({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String priceListId,
  }) =>
      _setDeleted(
        organizationId: organizationId,
        userId: userId,
        deviceId: deviceId,
        priceListId: priceListId,
        deleted: true,
      );

  @override
  Future<Result<void>> restorePriceList({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String priceListId,
  }) =>
      _setDeleted(
        organizationId: organizationId,
        userId: userId,
        deviceId: deviceId,
        priceListId: priceListId,
        deleted: false,
      );

  Future<Result<void>> _setDeleted({
    required String organizationId,
    required String userId,
    required String deviceId,
    required String priceListId,
    required bool deleted,
  }) async {
    try {
      if (!await _requireManage(organizationId, userId)) {
        return const FailureResult(
          PermissionFailure('You are not allowed to manage price lists.'),
        );
      }
      final row = await (_database.select(_database.priceLists)
            ..where(
              (r) =>
                  r.id.equals(priceListId) &
                  r.organizationId.equals(organizationId),
            ))
          .getSingleOrNull();
      if (row == null) {
        return const FailureResult(NotFoundFailure('Price list not found.'));
      }
      final now = DateTime.now();
      await _database.transaction(() async {
        await (_database.update(_database.priceLists)
              ..where((r) => r.id.equals(priceListId)))
            .write(
          PriceListsCompanion(
            deletedAt: Value(deleted ? now : null),
            isActive: Value(deleted ? false : row.isActive),
            updatedAt: Value(now),
            version: Value(row.version + 1),
          ),
        );
        await AuditEventWriter(_database).record(
          organizationId: organizationId,
          branchId: null,
          actorUserId: userId,
          action: deleted ? 'PRICE_LIST_DELETED' : 'PRICE_LIST_RESTORED',
          entityType: 'price_list',
          entityId: priceListId,
          occurredAt: now,
          details: {'deleted': deleted},
        );
        await _syncOutbox.enqueue(
          organizationId: organizationId,
          entityType: 'price_list',
          entityId: priceListId,
          operation: deleted ? SyncOperation.delete : SyncOperation.upsert,
          payload: {
            'id': priceListId,
            'deleted': deleted,
            'updated_at': now.toIso8601String(),
          },
          baseVersion: row.version,
          localVersion: row.version + 1,
          deviceId: deviceId,
          userId: userId,
        );
      });
      return const Success(null);
    } catch (error, stack) {
      AppLogger.error(
        'Price list delete failed',
        error: error,
        stackTrace: stack,
      );
      return const FailureResult(
        DatabaseFailure('Could not update the price list.'),
      );
    }
  }

  Future<bool> _requireManage(String organizationId, String userId) =>
      PermissionCheck(_database).has(
        userId: userId,
        organizationId: organizationId,
        permissionCode: ZxPermission.managePriceLists.code,
      );
}
