import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/sync/providers/sync_providers.dart';
import '../../../../core/utils/result.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../data/inventory_repository_impl.dart';
import '../../domain/entities/inventory_entities.dart';
import '../../domain/repositories/inventory_repository.dart';

final inventoryRepositoryProvider = Provider<InventoryRepository>((ref) {
  return InventoryRepositoryImpl(ref.watch(appDatabaseProvider));
});

final activeInventoryBranchIdProvider =
    NotifierProvider<ActiveInventoryBranchController, String?>(
  ActiveInventoryBranchController.new,
);

class ActiveInventoryBranchController extends Notifier<String?> {
  @override
  String? build() {
    final session = ref.watch(sessionControllerProvider);
    final activeId = session.branch?.id;
    if (activeId != null && session.canAccessBranch(activeId)) return activeId;
    return session.allowedBranches.isEmpty
        ? null
        : session.allowedBranches.first.id;
  }

  void select(String branchId) {
    final session = ref.read(sessionControllerProvider);
    if (!session.canAccessBranch(branchId)) return;
    state = branchId;
  }
}

@immutable
class InventoryFilter {
  const InventoryFilter({
    this.query = '',
    this.lowStockOnly = false,
  });

  final String query;
  final bool lowStockOnly;

  InventoryFilter copyWith({String? query, bool? lowStockOnly}) =>
      InventoryFilter(
        query: query ?? this.query,
        lowStockOnly: lowStockOnly ?? this.lowStockOnly,
      );
}

final inventoryFilterProvider =
    NotifierProvider<InventoryFilterController, InventoryFilter>(
  InventoryFilterController.new,
);

class InventoryFilterController extends Notifier<InventoryFilter> {
  @override
  InventoryFilter build() => const InventoryFilter();

  void setQuery(String query) => state = state.copyWith(query: query);
  void toggleLowStock() =>
      state = state.copyWith(lowStockOnly: !state.lowStockOnly);
}

final debouncedInventoryQueryProvider =
    StreamProvider.autoDispose<String>((ref) {
  final controller = StreamController<String>();
  Timer? timer;
  var query = ref.read(inventoryFilterProvider).query;
  controller.add(query);
  ref.listen(inventoryFilterProvider, (_, filter) {
    if (filter.query == query) return;
    query = filter.query;
    timer?.cancel();
    timer = Timer(const Duration(milliseconds: 275), () {
      if (!controller.isClosed) controller.add(query);
    });
  });
  ref.onDispose(() {
    timer?.cancel();
    controller.close();
  });
  return controller.stream;
});

final inventoryBranchesProvider = StreamProvider<List<InventoryBranch>>((ref) {
  final session = ref.watch(sessionControllerProvider);
  final organizationId = session.business?.id;
  if (organizationId == null) return Stream.value(const []);
  return ref
      .watch(inventoryRepositoryProvider)
      .watchBranches(organizationId)
      .map(
        (branches) => branches
            .where((branch) => session.canAccessBranch(branch.id))
            .toList(growable: false),
      );
});

final inventoryListProvider = StreamProvider<List<InventoryItem>>((ref) {
  final session = ref.watch(sessionControllerProvider);
  final organizationId = session.business?.id;
  final branchId = ref.watch(activeInventoryBranchIdProvider);
  final lowStockOnly = ref.watch(
    inventoryFilterProvider.select((filter) => filter.lowStockOnly),
  );
  final query = ref.watch(debouncedInventoryQueryProvider).value ?? '';
  if (organizationId == null ||
      branchId == null ||
      !session.canAccessBranch(branchId)) {
    return Stream.value(const []);
  }
  return ref.watch(inventoryRepositoryProvider).watchInventory(
        organizationId: organizationId,
        branchId: branchId,
        query: query,
        lowStockOnly: lowStockOnly,
      );
});

final inventorySummaryProvider = Provider<InventorySummary>((ref) {
  final items = ref.watch(allBranchInventoryProvider).value ?? const [];
  return InventorySummary.fromItems(items);
});

/// Unfiltered branch inventory used by forms and dashboard metrics.
final allBranchInventoryProvider = StreamProvider<List<InventoryItem>>((ref) {
  final session = ref.watch(sessionControllerProvider);
  final organizationId = session.business?.id;
  final branchId = ref.watch(activeInventoryBranchIdProvider);
  if (organizationId == null ||
      branchId == null ||
      !session.canAccessBranch(branchId)) {
    return Stream.value(const []);
  }
  return ref.watch(inventoryRepositoryProvider).watchInventory(
        organizationId: organizationId,
        branchId: branchId,
      );
});

final lowStockCountProvider = Provider<int>((ref) {
  final items = ref.watch(allBranchInventoryProvider).value ?? const [];
  return items.where((item) => item.isLowStock).length;
});

@immutable
class MovementFilter {
  const MovementFilter({this.type});
  final StockMovementType? type;
}

final movementFilterProvider =
    NotifierProvider<MovementFilterController, MovementFilter>(
  MovementFilterController.new,
);

class MovementFilterController extends Notifier<MovementFilter> {
  @override
  MovementFilter build() => const MovementFilter();

  void setType(StockMovementType? type) => state = MovementFilter(type: type);
}

final stockMovementsProvider = StreamProvider<List<StockMovementDetail>>((ref) {
  final session = ref.watch(sessionControllerProvider);
  final organizationId = session.business?.id;
  final branchId = ref.watch(activeInventoryBranchIdProvider);
  final filter = ref.watch(movementFilterProvider);
  if (organizationId == null ||
      branchId == null ||
      !session.canAccessBranch(branchId)) {
    return Stream.value(const []);
  }
  return ref.watch(inventoryRepositoryProvider).watchMovements(
        organizationId: organizationId,
        branchId: branchId,
        type: filter.type,
      );
});

class InventoryActions {
  InventoryActions(this._ref);
  final Ref _ref;

  InventoryRepository get _repository => _ref.read(inventoryRepositoryProvider);

  Result<_InventoryContext> _guard() {
    final session = _ref.read(sessionControllerProvider);
    final organizationId = session.business?.id;
    final userId = session.user?.id;
    if (organizationId == null || userId == null) {
      return const FailureResult(
        PermissionFailure('Select a business before changing inventory.'),
      );
    }
    if (!session.can(ZxPermission.manageInventory.code)) {
      return const FailureResult(
        PermissionFailure('You are not allowed to manage inventory.'),
      );
    }
    return Success(
      _InventoryContext(
        organizationId: organizationId,
        userId: userId,
      ),
    );
  }

  Future<Result<String>> applyAdjustment(StockAdjustmentDraft draft) async {
    final guard = _guard();
    final branchFailure = _ref
        .read(sessionControllerProvider.notifier)
        .requireBranch(draft.branchId);
    if (branchFailure != null) return FailureResult(branchFailure);
    final deviceId = await _ref.read(deviceIdentityProvider).getOrCreate();
    return guard.fold(
      FailureResult.new,
      (context) => _repository.applyAdjustment(
        organizationId: context.organizationId,
        userId: context.userId,
        deviceId: deviceId,
        draft: draft,
      ),
    );
  }

  Future<Result<String>> transferStock(StockTransferDraft draft) async {
    final guard = _guard();
    final controller = _ref.read(sessionControllerProvider.notifier);
    final sourceFailure = controller.requireBranch(draft.sourceBranchId);
    if (sourceFailure != null) return FailureResult(sourceFailure);
    final destinationFailure =
        controller.requireBranch(draft.destinationBranchId);
    if (destinationFailure != null) return FailureResult(destinationFailure);
    final deviceId = await _ref.read(deviceIdentityProvider).getOrCreate();
    return guard.fold(
      FailureResult.new,
      (context) => _repository.transferStock(
        organizationId: context.organizationId,
        userId: context.userId,
        deviceId: deviceId,
        draft: draft,
      ),
    );
  }
}

final inventoryActionsProvider = Provider(InventoryActions.new);

class _InventoryContext {
  const _InventoryContext({
    required this.organizationId,
    required this.userId,
  });

  final String organizationId;
  final String userId;
}
