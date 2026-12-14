import 'package:flutter/foundation.dart';

@immutable
class AccountingAccount {
  const AccountingAccount({
    required this.id,
    required this.code,
    required this.name,
    required this.accountType,
    required this.normalBalance,
  });

  final String id;
  final String code;
  final String name;
  final String accountType;
  final String normalBalance;
}

@immutable
class AccountingJournalLine {
  const AccountingJournalLine({
    required this.id,
    required this.journalId,
    required this.accountCode,
    required this.accountName,
    required this.transactionType,
    required this.debitMinor,
    required this.creditMinor,
    required this.occurredAt,
  });

  final String id;
  final String journalId;
  final String accountCode;
  final String accountName;
  final String transactionType;
  final int debitMinor;
  final int creditMinor;
  final DateTime occurredAt;
}

@immutable
class AccountingMonthlyAccount {
  const AccountingMonthlyAccount({
    required this.code,
    required this.name,
    required this.accountType,
    required this.debitMinor,
    required this.creditMinor,
  });

  final String code;
  final String name;
  final String accountType;
  final int debitMinor;
  final int creditMinor;

  int get netMinor => debitMinor - creditMinor;
}

@immutable
class AccountingMonthlySummary {
  const AccountingMonthlySummary({
    required this.periodStart,
    required this.periodEnd,
    required this.accounts,
  });

  final DateTime periodStart;
  final DateTime periodEnd;
  final List<AccountingMonthlyAccount> accounts;

  int get debitMinor =>
      accounts.fold(0, (sum, account) => sum + account.debitMinor);
  int get creditMinor =>
      accounts.fold(0, (sum, account) => sum + account.creditMinor);
}
