import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/core_providers.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../data/accounting_repository_impl.dart';
import '../../domain/entities/accounting_entities.dart';
import '../../domain/repositories/accounting_repository.dart';

final accountingRepositoryProvider = Provider<AccountingRepository>((ref) {
  return AccountingRepositoryImpl(ref.watch(appDatabaseProvider));
});

final accountingAccountsProvider =
    StreamProvider<List<AccountingAccount>>((ref) {
  final organizationId = ref.watch(sessionControllerProvider).business?.id;
  if (organizationId == null) return Stream.value(const []);
  return ref.watch(accountingRepositoryProvider).watchAccounts(organizationId);
});

final accountingPeriodProvider =
    NotifierProvider<AccountingPeriodController, DateTimeRange>(
  AccountingPeriodController.new,
);

class AccountingPeriodController extends Notifier<DateTimeRange> {
  @override
  DateTimeRange build() {
    final now = DateTime.now();
    return DateTimeRange(
      start: DateTime(now.year, now.month, 1),
      end: DateTime(now.year, now.month + 1, 1),
    );
  }

  void set(DateTime start, DateTime end) =>
      state = DateTimeRange(start: start, end: end);
}

final accountingMonthClosedProvider = FutureProvider<bool>((ref) {
  final organizationId = ref.watch(sessionControllerProvider).business?.id;
  if (organizationId == null) return Future.value(false);
  final period = ref.watch(accountingPeriodProvider);
  return ref.watch(accountingRepositoryProvider).isMonthClosed(
        organizationId: organizationId,
        from: period.start,
        to: period.end,
      );
});

final accountingSummaryProvider =
    FutureProvider<AccountingMonthlySummary?>((ref) {
  final session = ref.watch(sessionControllerProvider);
  final organizationId = session.business?.id;
  if (organizationId == null) return Future.value();
  final period = ref.watch(accountingPeriodProvider);
  return ref.watch(accountingRepositoryProvider).monthlySummary(
        organizationId: organizationId,
        from: period.start,
        to: period.end,
      );
});

final accountingJournalProvider =
    StreamProvider<List<AccountingJournalLine>>((ref) {
  final organizationId = ref.watch(sessionControllerProvider).business?.id;
  if (organizationId == null) return Stream.value(const []);
  final period = ref.watch(accountingPeriodProvider);
  return ref.watch(accountingRepositoryProvider).watchJournalLines(
        organizationId: organizationId,
        from: period.start,
        to: period.end,
      );
});
