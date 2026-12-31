import 'package:flutter/foundation.dart';

@immutable
class AppUser {
  const AppUser({
    required this.id,
    required this.username,
    required this.displayName,
  });
  final String id;
  final String username;
  final String displayName;
}

@immutable
class BusinessSummary {
  const BusinessSummary({
    required this.id,
    required this.name,
    required this.currencyCode,
  });
  final String id;
  final String name;
  final String currencyCode;
}

@immutable
class RoleSummary {
  const RoleSummary({required this.id, required this.name});

  final String id;
  final String name;
}

@immutable
class BranchSummary {
  const BranchSummary({
    required this.id,
    required this.organizationId,
    required this.name,
    required this.isMain,
  });
  final String id;
  final String organizationId;
  final String name;
  final bool isMain;
}

@immutable
class EmployeeSaleSummary {
  const EmployeeSaleSummary({
    required this.id,
    required this.receiptNumber,
    required this.totalMinor,
    required this.completedAt,
  });

  final String id;
  final String receiptNumber;
  final int totalMinor;
  final DateTime completedAt;
}

@immutable
class EmployeeSalesStats {
  const EmployeeSalesStats({
    required this.totalCount,
    required this.totalRevenueMinor,
    required this.todayCount,
    required this.todayRevenueMinor,
    required this.recentSales,
  });

  final int totalCount;
  final int totalRevenueMinor;
  final int todayCount;
  final int todayRevenueMinor;
  final List<EmployeeSaleSummary> recentSales;
}
