import '../../../../core/utils/result.dart';
import '../entities/customer_entities.dart';

abstract interface class CustomerRepository {
  Stream<List<CustomerListItem>> watchCustomers({
    required String organizationId,
    String query = '',
  });

  Future<CustomerDetail?> customerDetail({
    required String organizationId,
    required String customerId,
  });

  Stream<List<CustomerActivity>> watchActivity({
    required String organizationId,
    required String customerId,
  });

  Future<Result<String>> saveCustomer({
    required String organizationId,
    required String userId,
    required CustomerDraft draft,
    String? customerId,
  });

  Future<Result<void>> setActive({
    required String organizationId,
    required String userId,
    required String customerId,
    required bool isActive,
  });

  Future<Result<void>> deleteCustomer({
    required String organizationId,
    required String userId,
    required String customerId,
  });

  Future<Result<void>> restoreCustomer({
    required String organizationId,
    required String userId,
    required String customerId,
  });

  Future<Result<void>> recordPayment({
    required String organizationId,
    required String userId,
    required String customerId,
    required CustomerPaymentDraft payment,
  });
}
