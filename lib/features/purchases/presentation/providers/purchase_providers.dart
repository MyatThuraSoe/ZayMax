import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/sync/providers/sync_providers.dart';
import '../../../../core/undo/undo_service.dart';
import '../../../../core/utils/result.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../data/purchase_repository_impl.dart';
import '../../domain/entities/purchase_entities.dart';
import '../../domain/repositories/purchase_repository.dart';

final purchaseRepositoryProvider = Provider<PurchaseRepository>((ref) {
  return PurchaseRepositoryImpl(ref.watch(appDatabaseProvider));
});

final purchaseSearchProvider = NotifierProvider<_Search, String>(_Search.new);
final supplierSearchProvider = NotifierProvider<_SupplierSearch, String>(
  _SupplierSearch.new,
);

class _Search extends Notifier<String> {
  @override
  String build() => '';
  void setQuery(String value) => state = value;
}

class _SupplierSearch extends Notifier<String> {
  @override
  String build() => '';
  void setQuery(String value) => state = value;
}

final purchaseProductsProvider = StreamProvider<List<PurchaseProduct>>((ref) {
  final organizationId = ref.watch(sessionControllerProvider).business?.id;
  if (organizationId == null) return Stream.value(const []);
  return ref.watch(purchaseRepositoryProvider).watchPurchaseProducts(
        organizationId: organizationId,
        query: ref.watch(purchaseSearchProvider),
      );
});

final supplierManagementProvider = StreamProvider<List<SupplierSummary>>((ref) {
  final organizationId = ref.watch(sessionControllerProvider).business?.id;
  if (organizationId == null) return Stream.value(const []);
  final hidden = ref.watch(undoControllerProvider);
  return ref
      .watch(purchaseRepositoryProvider)
      .watchSuppliers(
        organizationId: organizationId,
        query: ref.watch(supplierSearchProvider),
        includeInactive: true,
      )
      .map(
        (items) => items
            .where((item) => !hidden.contains('supplier:${item.id}'))
            .toList(),
      );
});

final suppliersProvider = StreamProvider<List<SupplierSummary>>((ref) {
  final organizationId = ref.watch(sessionControllerProvider).business?.id;
  if (organizationId == null) return Stream.value(const []);
  final hidden = ref.watch(undoControllerProvider);
  return ref
      .watch(purchaseRepositoryProvider)
      .watchSuppliers(
        organizationId: organizationId,
        query: ref.watch(supplierSearchProvider),
      )
      .map(
        (items) => items
            .where((item) => !hidden.contains('supplier:${item.id}'))
            .toList(),
      );
});

final purchasesProvider = StreamProvider<List<PurchaseSummary>>((ref) {
  final session = ref.watch(sessionControllerProvider);
  final organizationId = session.business?.id;
  if (organizationId == null) return Stream.value(const []);
  return ref.watch(purchaseRepositoryProvider).watchPurchases(
        organizationId: organizationId,
        branchId: session.branch?.id,
      );
});

/// Line-level detail for one purchase. Re-reads whenever the purchases list
/// changes, so receiving stock or returning to a supplier refreshes the
/// received and returned quantities shown on the detail and return screens.
final purchaseDetailProvider =
    FutureProvider.family<PurchaseDetail?, String>((ref, purchaseId) {
  final organizationId = ref.watch(sessionControllerProvider).business?.id;
  if (organizationId == null) return Future.value();
  ref.watch(purchasesProvider);
  return ref.watch(purchaseRepositoryProvider).purchaseDetail(
        organizationId: organizationId,
        purchaseId: purchaseId,
      );
});

@immutable
class PurchaseCartLine {
  const PurchaseCartLine({
    required this.product,
    required this.quantity,
    required this.unitCostMinor,
  });

  final PurchaseProduct product;
  final int quantity;
  final int unitCostMinor;
  int get totalMinor => quantity * unitCostMinor;

  PurchaseCartLine copyWith({int? quantity, int? unitCostMinor}) =>
      PurchaseCartLine(
        product: product,
        quantity: quantity ?? this.quantity,
        unitCostMinor: unitCostMinor ?? this.unitCostMinor,
      );
}

@immutable
class PurchaseCartState {
  const PurchaseCartState({
    required this.idempotencyKey,
    this.supplier,
    this.lines = const [],
  });

  final String idempotencyKey;
  final SupplierSummary? supplier;
  final List<PurchaseCartLine> lines;
  int get totalMinor => lines.fold(0, (sum, line) => sum + line.totalMinor);

  PurchaseCartState copyWith({
    String? idempotencyKey,
    SupplierSummary? supplier,
    List<PurchaseCartLine>? lines,
  }) =>
      PurchaseCartState(
        idempotencyKey: idempotencyKey ?? this.idempotencyKey,
        supplier: supplier ?? this.supplier,
        lines: lines ?? this.lines,
      );
}

final purchaseCartProvider =
    NotifierProvider<PurchaseCartController, PurchaseCartState>(
  PurchaseCartController.new,
);

class PurchaseCartController extends Notifier<PurchaseCartState> {
  final Uuid _uuid = const Uuid();

  @override
  PurchaseCartState build() => PurchaseCartState(idempotencyKey: _uuid.v4());

  void selectSupplier(SupplierSummary supplier) {
    state = state.copyWith(supplier: supplier);
  }

  void add(PurchaseProduct product) {
    final lines = [...state.lines];
    final index = lines.indexWhere(
      (line) => line.product.variantId == product.variantId,
    );
    if (index < 0) {
      lines.add(
        PurchaseCartLine(
          product: product,
          quantity: 1,
          unitCostMinor: product.unitCostMinor,
        ),
      );
    } else {
      lines[index] = lines[index].copyWith(quantity: lines[index].quantity + 1);
    }
    state = state.copyWith(lines: lines);
  }

  void update(String variantId, {int? quantity, int? unitCostMinor}) {
    final lines = [...state.lines];
    final index = lines.indexWhere(
      (line) => line.product.variantId == variantId,
    );
    if (index < 0) return;
    if (quantity != null && quantity <= 0) {
      lines.removeAt(index);
    } else {
      lines[index] = lines[index].copyWith(
        quantity: quantity,
        unitCostMinor: unitCostMinor,
      );
    }
    state = state.copyWith(lines: lines);
  }

  void clear() => state = PurchaseCartState(idempotencyKey: _uuid.v4());
}

class PurchaseActions {
  PurchaseActions(this._ref);
  final Ref _ref;

  Future<Result<String>> createSupplier({
    required String name,
    String? contactName,
    String? phone,
    String? email,
    String? address,
  }) async {
    final session = _ref.read(sessionControllerProvider);
    final organizationId = session.business?.id;
    final userId = session.user?.id;
    if (organizationId == null ||
        userId == null ||
        !session.can(ZxPermission.managePurchases.code)) {
      return const FailureResult(
        PermissionFailure('You are not allowed to manage suppliers.'),
      );
    }
    return _ref.read(purchaseRepositoryProvider).createSupplier(
          organizationId: organizationId,
          userId: userId,
          name: name,
          contactName: contactName,
          phone: phone,
          email: email,
          address: address,
        );
  }

  Future<Result<void>> updateSupplier({
    required String supplierId,
    required String name,
    String? contactName,
    String? phone,
    String? email,
    String? address,
  }) async {
    final session = _ref.read(sessionControllerProvider);
    final organizationId = session.business?.id;
    final userId = session.user?.id;
    if (organizationId == null ||
        userId == null ||
        !session.can(ZxPermission.managePurchases.code)) {
      return const FailureResult(
        PermissionFailure('You are not allowed to manage suppliers.'),
      );
    }
    return _ref.read(purchaseRepositoryProvider).updateSupplier(
          organizationId: organizationId,
          userId: userId,
          supplierId: supplierId,
          name: name,
          contactName: contactName,
          phone: phone,
          email: email,
          address: address,
        );
  }

  Future<Result<void>> setSupplierActive({
    required String supplierId,
    required bool isActive,
  }) async {
    final session = _ref.read(sessionControllerProvider);
    final organizationId = session.business?.id;
    final userId = session.user?.id;
    if (organizationId == null ||
        userId == null ||
        !session.can(ZxPermission.managePurchases.code)) {
      return const FailureResult(
        PermissionFailure('You are not allowed to manage suppliers.'),
      );
    }
    return _ref.read(purchaseRepositoryProvider).setSupplierActive(
          organizationId: organizationId,
          userId: userId,
          supplierId: supplierId,
          isActive: isActive,
        );
  }

  Future<Result<void>> deleteSupplier(String supplierId) {
    final session = _ref.read(sessionControllerProvider);
    final organizationId = session.business?.id;
    final userId = session.user?.id;
    if (organizationId == null ||
        userId == null ||
        !session.can(ZxPermission.managePurchases.code)) {
      return Future.value(
        const FailureResult(
          PermissionFailure('You are not allowed to manage suppliers.'),
        ),
      );
    }
    return _ref.read(purchaseRepositoryProvider).deleteSupplier(
          organizationId: organizationId,
          userId: userId,
          supplierId: supplierId,
        );
  }

  Future<Result<void>> restoreSupplier(String supplierId) {
    final session = _ref.read(sessionControllerProvider);
    final organizationId = session.business?.id;
    final userId = session.user?.id;
    if (organizationId == null ||
        userId == null ||
        !session.can(ZxPermission.managePurchases.code)) {
      return Future.value(
        const FailureResult(
          PermissionFailure('You are not allowed to manage suppliers.'),
        ),
      );
    }
    return _ref.read(purchaseRepositoryProvider).restoreSupplier(
          organizationId: organizationId,
          userId: userId,
          supplierId: supplierId,
        );
  }

  Future<Result<String>> createPurchase({
    String? supplierInvoiceNumber,
    String? note,
  }) async {
    final session = _ref.read(sessionControllerProvider);
    final organizationId = session.business?.id;
    final branchId = session.branch?.id;
    final userId = session.user?.id;
    final cart = _ref.read(purchaseCartProvider);
    if (organizationId == null || branchId == null || userId == null) {
      return const FailureResult(
        PermissionFailure('Select a business and branch first.'),
      );
    }
    if (!session.can(ZxPermission.managePurchases.code)) {
      return const FailureResult(
        PermissionFailure('You are not allowed to create purchases.'),
      );
    }
    // Fast application-layer branch guard. The repository re-checks the same
    // rule inside its transaction, so this only improves the error, it is not
    // the security boundary.
    final branchFailure =
        _ref.read(sessionControllerProvider.notifier).requireBranch(branchId);
    if (branchFailure != null) return FailureResult(branchFailure);
    if (cart.supplier == null) {
      return const FailureResult(ValidationFailure('Select a supplier.'));
    }
    final deviceId = await _deviceId();
    final result = await _ref.read(purchaseRepositoryProvider).createPurchase(
          organizationId: organizationId,
          userId: userId,
          deviceId: deviceId,
          draft: PurchaseDraft(
            branchId: branchId,
            supplierId: cart.supplier!.id,
            lines: [
              for (final line in cart.lines)
                PurchaseLineDraft(
                  variantId: line.product.variantId,
                  quantity: line.quantity,
                  unitCostMinor: line.unitCostMinor,
                ),
            ],
            idempotencyKey: cart.idempotencyKey,
            supplierInvoiceNumber: supplierInvoiceNumber,
            note: note,
          ),
        );
    result.fold(
      (_) {},
      (_) => _ref.read(purchaseCartProvider.notifier).clear(),
    );
    return result;
  }

  Future<Result<void>> receive(String purchaseId) async {
    final values = _sessionValues();
    if (values == null) {
      return const FailureResult(
        PermissionFailure('You are not allowed to receive purchases.'),
      );
    }

    return _ref.read(purchaseRepositoryProvider).receivePurchase(
          organizationId: values.$1,
          userId: values.$2,
          deviceId: await _deviceId(),
          purchaseId: purchaseId,
        );
  }

  Future<Result<void>> receiveItems(PurchaseReceiveDraft draft) async {
    final values = _sessionValues();
    if (values == null) {
      return const FailureResult(
        PermissionFailure('You are not allowed to receive purchases.'),
      );
    }
    return _ref.read(purchaseRepositoryProvider).receivePurchaseItems(
          organizationId: values.$1,
          userId: values.$2,
          deviceId: await _deviceId(),
          draft: draft,
        );
  }

  Future<Result<void>> closeShort(PurchaseCloseDraft draft) async {
    final values = _sessionValues();
    if (values == null) {
      return const FailureResult(
        PermissionFailure('You are not allowed to manage purchases.'),
      );
    }
    return _ref.read(purchaseRepositoryProvider).closePurchaseShort(
          organizationId: values.$1,
          userId: values.$2,
          deviceId: await _deviceId(),
          draft: draft,
        );
  }

  Future<Result<String>> pay({
    required String purchaseId,
    required int amountMinor,
    required String idempotencyKey,
    String? reference,
  }) async {
    final values = _sessionValues();
    if (values == null) {
      return const FailureResult(
        PermissionFailure('You are not allowed to record purchase payments.'),
      );
    }
    return _ref.read(purchaseRepositoryProvider).addPayment(
          organizationId: values.$1,
          userId: values.$2,
          draft: PurchasePaymentDraft(
            purchaseId: purchaseId,
            amountMinor: amountMinor,
            idempotencyKey: idempotencyKey,
            reference: reference,
          ),
        );
  }

  Future<Result<String>> supplierReturn(SupplierReturnDraft draft) async {
    final values = _sessionValues();
    if (values == null) {
      return const FailureResult(
        PermissionFailure('You are not allowed to return supplier stock.'),
      );
    }
    final branchFailure = _ref
        .read(sessionControllerProvider.notifier)
        .requireBranch(draft.branchId);
    if (branchFailure != null) return FailureResult(branchFailure);
    return _ref.read(purchaseRepositoryProvider).returnToSupplier(
          organizationId: values.$1,
          userId: values.$2,
          deviceId: await _deviceId(),
          draft: draft,
        );
  }

  (String, String)? _sessionValues() {
    final session = _ref.read(sessionControllerProvider);
    final organizationId = session.business?.id;
    final userId = session.user?.id;
    if (organizationId == null ||
        userId == null ||
        !session.can(ZxPermission.managePurchases.code)) {
      return null;
    }
    return (organizationId, userId);
  }

  Future<String> _deviceId() async =>
      _ref.read(deviceIdentityProvider).getOrCreate();
}

final purchaseActionsProvider = Provider(PurchaseActions.new);
