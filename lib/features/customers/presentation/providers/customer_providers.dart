import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/undo/undo_service.dart';
import '../../../../core/utils/result.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../data/customer_repository_impl.dart';
import '../../domain/entities/customer_entities.dart';
import '../../domain/repositories/customer_repository.dart';

final customerRepositoryProvider = Provider<CustomerRepository>((ref) {
  return CustomerRepositoryImpl(ref.watch(appDatabaseProvider));
});

final customerSearchProvider = NotifierProvider<CustomerSearch, String>(
  CustomerSearch.new,
);

class CustomerSearch extends Notifier<String> {
  @override
  String build() => '';
  void setQuery(String value) => state = value;
}

final customersProvider = StreamProvider<List<CustomerListItem>>((ref) {
  final organizationId = ref.watch(sessionControllerProvider).business?.id;
  if (organizationId == null) return Stream.value(const []);
  final hidden = ref.watch(undoControllerProvider);
  return ref
      .watch(customerRepositoryProvider)
      .watchCustomers(
        organizationId: organizationId,
        query: ref.watch(customerSearchProvider),
      )
      .map(
        (items) => items
            .where((item) => !hidden.contains('customer:${item.id}'))
            .toList(),
      );
});

final customerDetailProvider =
    FutureProvider.family<CustomerDetail?, String>((ref, customerId) {
  final organizationId = ref.watch(sessionControllerProvider).business?.id;
  if (organizationId == null) return Future.value();
  ref.watch(customersProvider);
  return ref.watch(customerRepositoryProvider).customerDetail(
        organizationId: organizationId,
        customerId: customerId,
      );
});

final customerActivityProvider =
    StreamProvider.family<List<CustomerActivity>, String>((ref, customerId) {
  final organizationId = ref.watch(sessionControllerProvider).business?.id;
  if (organizationId == null) return Stream.value(const []);
  return ref.watch(customerRepositoryProvider).watchActivity(
        organizationId: organizationId,
        customerId: customerId,
      );
});

class CustomerActions {
  CustomerActions(this._ref);
  final Ref _ref;

  Future<Result<String>> save(CustomerDraft draft, {String? customerId}) {
    final session = _ref.read(sessionControllerProvider);
    final organizationId = session.business?.id;
    final userId = session.user?.id;
    if (organizationId == null ||
        userId == null ||
        !session.can(ZxPermission.manageCustomers.code)) {
      return Future.value(
        const FailureResult(
          PermissionFailure('You are not allowed to manage customers.'),
        ),
      );
    }
    return _ref.read(customerRepositoryProvider).saveCustomer(
          organizationId: organizationId,
          userId: userId,
          customerId: customerId,
          draft: draft,
        );
  }

  Future<Result<void>> recordPayment(
    String customerId,
    CustomerPaymentDraft payment,
  ) {
    final session = _ref.read(sessionControllerProvider);
    final organizationId = session.business?.id;
    final userId = session.user?.id;
    if (organizationId == null ||
        userId == null ||
        !session.can(ZxPermission.processSales.code)) {
      return Future.value(
        const FailureResult(
          PermissionFailure('You are not allowed to record customer payments.'),
        ),
      );
    }
    return _ref.read(customerRepositoryProvider).recordPayment(
          organizationId: organizationId,
          userId: userId,
          customerId: customerId,
          payment: payment,
        );
  }

  Future<Result<void>> setActive(String customerId, bool active) {
    final session = _ref.read(sessionControllerProvider);
    final organizationId = session.business?.id;
    final userId = session.user?.id;
    if (organizationId == null ||
        userId == null ||
        !session.can(ZxPermission.manageCustomers.code)) {
      return Future.value(
        const FailureResult(
          PermissionFailure('You are not allowed to manage customers.'),
        ),
      );
    }
    return _ref.read(customerRepositoryProvider).setActive(
          organizationId: organizationId,
          userId: userId,
          customerId: customerId,
          isActive: active,
        );
  }

  Future<Result<void>> deleteCustomer(String customerId) {
    final session = _ref.read(sessionControllerProvider);
    final organizationId = session.business?.id;
    final userId = session.user?.id;
    if (organizationId == null ||
        userId == null ||
        !session.can(ZxPermission.manageCustomers.code)) {
      return Future.value(
        const FailureResult(
          PermissionFailure('You are not allowed to manage customers.'),
        ),
      );
    }
    return _ref.read(customerRepositoryProvider).deleteCustomer(
          organizationId: organizationId,
          userId: userId,
          customerId: customerId,
        );
  }

  Future<Result<void>> restoreCustomer(String customerId) {
    final session = _ref.read(sessionControllerProvider);
    final organizationId = session.business?.id;
    final userId = session.user?.id;
    if (organizationId == null ||
        userId == null ||
        !session.can(ZxPermission.manageCustomers.code)) {
      return Future.value(
        const FailureResult(
          PermissionFailure('You are not allowed to manage customers.'),
        ),
      );
    }
    return _ref.read(customerRepositoryProvider).restoreCustomer(
          organizationId: organizationId,
          userId: userId,
          customerId: customerId,
        );
  }
}

final customerActionsProvider = Provider(CustomerActions.new);
