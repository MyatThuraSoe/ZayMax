import '../../../../core/utils/result.dart';
import '../entities/accounting_entities.dart';

abstract interface class AccountingRepository {
  Stream<List<AccountingAccount>> watchAccounts(String organizationId);

  Stream<List<AccountingJournalLine>> watchJournalLines({
    required String organizationId,
    required DateTime from,
    required DateTime to,
  });

  Future<AccountingMonthlySummary> monthlySummary({
    required String organizationId,
    required DateTime from,
    required DateTime to,
  });

  Future<bool> isMonthClosed({
    required String organizationId,
    required DateTime from,
    required DateTime to,
  });

  Future<Result<void>> closeMonth({
    required String organizationId,
    required String userId,
    required DateTime from,
    required DateTime to,
  });

  Future<Result<void>> reopenMonth({
    required String organizationId,
    required String userId,
    required DateTime from,
    required DateTime to,
  });
}
